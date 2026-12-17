#!/bin/bash
# Builds the install ISO: Arch's releng profile plus git, installer/, a git
# bundle of the dotfiles (all release tags) and the package repo of the newest
# release (build-repo.sh), so an install needs no network at all. The installed
# system updates from the normal mirrors afterwards.
# Usage: build.sh <dotfiles git repo> [--dev] [--resume]
#   --dev  adds this user's SSH public key for root, and the Wi-Fi profiles in
#          ~/.config/dotfiles/dev-wifi/, to drive a test machine; never use it
#          for an ISO that leaves this desk.
set -euo pipefail

source_repo="$(readlink -f "${1:?usage: build.sh <dotfiles git repo> [--dev] [--resume]}")"
dev=false
shift
export ISO_RESUME=false
for option in "$@"; do
    case "$option" in
        --dev) dev=true ;;
        --resume) ISO_RESUME=true ;;
        *) echo "Unknown option: $option" >&2; exit 2 ;;
    esac
done
installer="$(dirname "$(dirname "$(readlink -f "$0")")")"
# Not /tmp: it is RAM on Arch, and a build needs several GiB.
work="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/iso"
profile="$work/profile"
mkdir -p "$work"
exec 9>"$work/build.lock"
flock -n 9 || { echo "Another ISO build is running" >&2; exit 1; }

release="$(git -C "$source_repo" tag -l '[0-9]*' --sort=-v:refname | sed -n 1p)"
if [[ -z $release ]]; then
    echo "error: $source_repo has no release tags" >&2
    exit 1
fi

# The manifests of the release the installer will install, not of the working tree.
ISO_RESUME_KEY="$({
    git -C "$source_repo" rev-parse "$release^{commit}"
    sha256sum "$installer"/iso/{build-repo,build-in-chroot,sources,checkpoints}.sh
    sha256sum "$installer/../lib/custom-recipe.sh"
} | sha256sum)"
export ISO_RESUME_KEY
rm -rf "$work/release"
mkdir -p "$work/release"
git -C "$source_repo" archive "$release" | tar -x -C "$work/release"
"$installer/iso/build-repo.sh" "$work/release" "$work/repo"

# The GTK theme is not a package: dotfiles-theme installs the release's pinned
# archive, and finds it in the user's cache when the installer puts it there.
theme_pin="$work/release/defaults/gtk/mactahoe.conf"
theme_tag="$(sed -n 's/^TAG=//p' "$theme_pin")"
theme_archive="$work/MacTahoe-gtk-theme-$theme_tag.tar.gz"
[[ -f $theme_archive ]] || curl -fsSL -o "$theme_archive" \
    "https://github.com/vinceliuice/MacTahoe-gtk-theme/archive/refs/tags/$theme_tag.tar.gz"
echo "$(sed -n 's/^SHA256=//p' "$theme_pin")  $theme_archive" | sha256sum -c --quiet - || {
    rm -f "$theme_archive"
    echo "error: MacTahoe $theme_tag does not match its pinned checksum" >&2
    exit 1
}

rm -rf "$profile"
mkdir -p "$work/out"
cp -r /usr/share/archiso/configs/releng "$profile"
# The installer draws itself through kmscon with JetBrains Mono.
for package in git kmscon ttf-jetbrains-mono-nerd plymouth; do
    grep -qx "$package" "$profile/packages.x86_64" || echo "$package" >>"$profile/packages.x86_64"
done

# The live system boots like the installed one: no menu (Space still opens it),
# the Workspace splash over the boot text, and no Arch welcome before the UI.
cp -r "$(dirname "$installer")/system/plymouth/root/." "$profile/airootfs/"
sed -i 's/ modconf / modconf plymouth /' "$profile/airootfs/etc/mkinitcpio.conf.d/archiso.conf"
printf 'timeout 0\ndefault 01-archiso-linux.conf\n' >"$profile/efiboot/loader/loader.conf"
: >"$profile/airootfs/etc/motd"
# Plymouth normally quits when the console starts, and the screen then stays
# black for seconds while the live system builds its pacman keyring before
# login. start.sh quits it instead, right before kmscon takes the screen.
for unit in plymouth-quit plymouth-quit-wait; do
    mkdir -p "$profile/airootfs/etc/systemd/system/$unit.service.d"
    printf '[Service]\nExecStart=\nExecStart=/usr/bin/true\n' >"$profile/airootfs/etc/systemd/system/$unit.service.d/start-sh-quits.conf"
done
cat >"$profile/airootfs/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<'GETTY'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --noreset --noclear --noissue --skip-login --login-options "-f root" - ${TERM}
GETTY

mkdir -p "$profile/airootfs/root/installer"
cp "$installer/install.sh" "$installer/ui.sh" "$installer/start.sh" "$installer/logo.txt" \
    "$installer/answers.example" "$installer/pacman-offline.conf" "$profile/airootfs/root/installer/"
# The first console starts the installer instead of leaving a root shell.
# shellcheck disable=SC2016 # expands at login, not here
echo '[[ $(tty) == /dev/tty1 ]] && /root/installer/start.sh' >>"$profile/airootfs/root/.zlogin"
mkdir -p "$profile/airootfs/opt"
# Hard links: the repo is several GiB and mkarchiso only reads it.
cp -al "$work/repo" "$profile/airootfs/opt/workspace-repo"
mkdir -p "$profile/airootfs/opt/workspace-sources"
cp "$theme_archive" "$profile/airootfs/opt/workspace-sources/"
# One commit holding the release's tree, not the repository: its history has
# the maintainer's email on every commit and credentials that were committed
# and later removed. The updater only checks out tags, so an installed copy
# needs no ancestry.
flat="$work/flat"
rm -rf "$flat"
mkdir -p "$flat"
git -C "$source_repo" archive "$release" | tar -x -C "$flat"
"$(dirname "$installer")/.githooks/scan-leaks" dir "$flat" || {
    echo "build.sh: $release contains a leak; nothing was bundled" >&2
    exit 1
}
git -C "$flat" init --quiet --initial-branch=release
git -C "$flat" add --all
GIT_AUTHOR_NAME=Workspace GIT_AUTHOR_EMAIL=release@workspace.invalid \
    GIT_COMMITTER_NAME=Workspace GIT_COMMITTER_EMAIL=release@workspace.invalid \
    git -C "$flat" -c commit.gpgsign=false commit --quiet --message "$release"
git -C "$flat" tag "$release"
git -C "$flat" bundle create --quiet "$profile/airootfs/root/dotfiles.bundle" HEAD --tags

# The label's $(date …) stays literal: profiledef.sh evaluates it at build time.
# shellcheck disable=SC2016
sed -i -e 's/^iso_name=.*/iso_name="dotfiles"/' \
    -e 's/^iso_label=.*/iso_label="DOTFILES_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"/' \
    -e 's/^iso_application=.*/iso_application="Dotfiles installer"/' "$profile/profiledef.sh"
sed -i 's|^file_permissions=(|file_permissions=(\n  ["/root/installer/install.sh"]="0:0:755"\n  ["/root/installer/ui.sh"]="0:0:755"\n  ["/root/installer/start.sh"]="0:0:755"|' "$profile/profiledef.sh"
# The squashfs now holds the package repo: archiso would copy all of it to RAM,
# and xz spends most of the build recompressing packages that are already zstd.
cat >>"$profile/profiledef.sh" <<'PROFILE'
kernel_params_x86_64="copytoram=n quiet splash loglevel=3"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
PROFILE

if ! $dev; then
    # The installer is offline and local; releng's sshd (root login allowed,
    # blocked only by the empty password) has no use on a release ISO.
    rm -f "$profile/airootfs/etc/systemd/system/multi-user.target.wants/sshd.service" \
        "$profile/airootfs/etc/ssh/sshd_config.d/10-archiso.conf"
fi

if $dev; then
    # Named apart so a dev ISO, with an SSH key and Wi-Fi passwords, is never
    # mistaken for a release.
    sed -i 's/^iso_name=.*/iso_name="dotfiles-DEV"/' "$profile/profiledef.sh"
    key="$(find "$HOME/.ssh" -maxdepth 1 -name "id_*.pub" | sort | sed -n 1p)"
    mkdir -p "$profile/airootfs/root/.ssh"
    cp "$key" "$profile/airootfs/root/.ssh/authorized_keys"
    sed -i 's|^file_permissions=(|file_permissions=(\n  ["/root/.ssh"]="0:0:700"\n  ["/root/.ssh/authorized_keys"]="0:0:600"|' "$profile/profiledef.sh"
    echo "dev build: $(basename "$key") can log in as root, and as the user once installed"
    # A Wi-Fi-only test laptop has to join the network before it can be reached;
    # iwd network profiles placed here are copied into the live system.
    wifi_profiles="$HOME/.config/dotfiles/dev-wifi"
    if compgen -G "$wifi_profiles/*.psk" >/dev/null; then
        mkdir -p "$profile/airootfs/var/lib/iwd"
        cp "$wifi_profiles"/*.psk "$profile/airootfs/var/lib/iwd/"
        sed -i 's|^file_permissions=(|file_permissions=(\n  ["/var/lib/iwd"]="0:0:700"|' "$profile/profiledef.sh"
        for psk in "$wifi_profiles"/*.psk; do
            sed -i "s|^file_permissions=(|file_permissions=(\n  [\"/var/lib/iwd/$(basename "$psk")\"]=\"0:0:600\"|" "$profile/profiledef.sh"
        done
        echo "dev build: joins Wi-Fi $(basename -s .psk -a "$wifi_profiles"/*.psk | paste -sd ' ')"
    fi
fi

# The log is written as the user on purpose; only mkarchiso needs root.
stage="$(mktemp -d "$work/image.XXXXXX")"
# shellcheck disable=SC2024
sudo mkarchiso -r -w "$stage/build" -o "$stage" "$profile" >"$work/build.log" 2>&1 || {
    tail -20 "$work/build.log" >&2
    exit 1
}
images=("$stage"/*.iso)
[[ ${#images[@]} == 1 && -f ${images[0]} ]]
"$installer/iso/verify.sh" "${images[0]}"
mv "${images[0]}" "${images[0]}.sha256" "$work/out/"
rmdir "$stage"
echo "$work/out/${images[0]##*/}"
