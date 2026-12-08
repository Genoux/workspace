#!/bin/bash
# Runs inside a throwaway Arch chroot made by build-repo.sh: builds the AUR
# packages, the custom.package repos, the owned recipes and the rebuilds, and copies the
# packages to /out. Inputs under /src: aur.list, custom/<repo>/, pkgbuilds/<name>/,
# rebuild.list, rebuild-sources/<name>/ and packages.sh.
set -euo pipefail

if [[ ${1:-} != --as-builder ]]; then
    sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
    pacman -Syu --noconfirm --needed git sudo >/dev/null
    # GraalVM's native-image (the limine hooks) exits 30 with no message
    # unless a UTF-8 locale exists.
    sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
    locale-gen >/dev/null
    useradd -m builder
    echo 'builder ALL=(ALL:ALL) NOPASSWD: ALL' >/etc/sudoers.d/builder
    # Debug split packages are never installed; building them only costs time.
    echo 'OPTIONS+=(!debug)' >/etc/makepkg.conf.d/no-debug.conf
    # sudo resets the environment, so the locale is handed over explicitly.
    exec sudo -u builder -H env LANG=en_US.UTF-8 "$0" --as-builder
fi

cd "$HOME"
collect() {
    # Packages sit at the top of each build directory; deeper, a failed install
    # can leave root-owned pkg/ trees that find cannot read.
    find "$@" -maxdepth 2 -name '*.pkg.tar.zst' -exec cp {} /out/ \;
}

# yay itself is in aur.list; built first by hand because it builds the rest.
git clone --quiet https://aur.archlinux.org/yay.git
(cd yay && makepkg -si --noconfirm >/dev/null)
collect yay

mapfile -t aur < <(grep -vx yay /src/aur.list)
mkdir -p "$HOME/aur"
# yay installs what it builds, and some packages cannot install into a chroot
# (the limine hooks look for a real boot partition), so a failed install is
# tolerated here; build-repo.sh then checks that every package was built.
yay -S --noconfirm --needed --answerdiff None --answerclean None --answeredit None \
    --builddir "$HOME/aur" "${aur[@]}" || true
collect aur

for recipe in /src/custom/* /src/pkgbuilds/*; do
    [[ -f $recipe/PKGBUILD ]] || continue
    cp -r "$recipe" "$HOME/own-$(basename "$recipe")"
    (cd "$HOME/own-$(basename "$recipe")" && makepkg -s --noconfirm)
    collect "$HOME/own-$(basename "$recipe")"
done

# Arch's recipe at the version these repos carry, built against the libraries
# they carry (packages/rebuild.package says why). Each revision is recorded so
# the installed system does not rebuild until something moves.
# packages.sh reads both at load; only rebuild_revision is used here.
DOTFILES_PATH=/src DOTFILES_STATE=/tmp
# shellcheck source=../../lib/packages.sh
source /src/packages.sh
: >/out/rebuilt
while read -r name libraries; do
    version="$(pacman -Si "$name" | awk -F' *: ' '$1 == "Version" { print $2; exit }')"
    git clone --quiet --depth 1 --branch "${version/:/-}" \
        "https://gitlab.archlinux.org/archlinux/packaging/packages/$name.git" "$HOME/rebuild-$name"
    cp -r "/src/rebuild-sources/$name/." "$HOME/rebuild-$name/"
    (cd "$HOME/rebuild-$name" && makepkg -s --noconfirm)
    collect "$HOME/rebuild-$name"
    # shellcheck disable=SC2086 # one argument per library
    printf 'rebuild/%s %s\n' "$name" "$(rebuild_revision "$name" $libraries)" >>/out/rebuilt
done </src/rebuild.list
