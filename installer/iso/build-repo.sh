#!/bin/bash
# Builds the package repo the ISO installs from, so an install needs no network
# and compiles nothing: every manifest package with all its dependencies, the
# AUR, custom.package and owned packages prebuilt, and the drivers for every
# GPU and CPU (the installer picks one set). The AUR side builds in a throwaway
# Arch chroot under the work directory, so nothing gets installed on this machine.
# Usage: build-repo.sh <dotfiles checkout> <output dir>
set -euo pipefail

dotfiles="$(readlink -f "${1:?usage: build-repo.sh <dotfiles checkout> <output dir>}")"
repo_dir="$(readlink -m "${2:?usage: build-repo.sh <dotfiles checkout> <output dir>}")"
here="$(dirname "$(readlink -f "$0")")"
work="$repo_dir.work"
source "$here/sources.sh"
# shellcheck source=../../lib/custom-recipe.sh
source "$here/../../lib/custom-recipe.sh"

DOTFILES_PATH="$dotfiles"
DOTFILES_STATE="$work"
# Every ISO install boots Limine, so the repo carries its stack (lib/packages.sh).
BOOT=limine
# shellcheck source=../../lib/packages.sh
source "$dotfiles/lib/packages.sh"

step() { printf '==> %s\n' "$*"; }

prepare_sources() {
    step "Collecting the recipes"
    release_chroot
    sudo rm -rf --one-file-system "$repo_dir" "$work"
    mkdir -p "$repo_dir" "$work/src/custom"
    aur_packages >"$work/src/aur.list"
    cp -r "$PACKAGES_DIR/pkgbuilds" "$work/src/pkgbuilds"
    if grep -qx mactahoe-icon-theme "$work/src/aur.list"; then
        local icons="$work/src/pkgbuilds/mactahoe-icon-theme"
        git clone -q --depth 1 https://aur.archlinux.org/mactahoe-icon-theme.git "$icons"
        prepare_icons "$icons" "$repo_dir.sources" "${XDG_CACHE_HOME:-$HOME/.cache}/yay/mactahoe-icon-theme"
        sed -i '/^mactahoe-icon-theme$/d' "$work/src/aur.list"
    fi
    rebuild_entries >"$work/src/rebuild.list"
    cp "$dotfiles/lib/packages.sh" "$work/src/packages.sh"
    # The sources this machine downloaded for its own rebuilds, so the ISO
    # does not need every upstream host up: makepkg still checks each against
    # the recipe's checksums. On 2026-12-08 quickshell's host was down for hours.
    local name cached file
    while read -r name _; do
        cached="$(rebuild_directory "$name")"
        mkdir -p "$work/src/rebuild-sources/$name"
        [[ -d $cached/.git ]] || continue
        while IFS= read -r file; do
            cp "$cached/$file" "$work/src/rebuild-sources/$name/"
        done < <(git -C "$cached" ls-files --others -- ':!out')
    done < <(rebuild_entries)
    local repository checkout recipe_dir recipe_revision
    while IFS= read -r repository; do
        # The ISO is public: a private repo would publish its code there.
        if [[ $(gh repo view "$repository" --json isPrivate --jq .isPrivate) != false ]]; then
            echo "error: $repository is private or unreachable; custom.package must list public repos" >&2
            exit 1
        fi
        checkout="$work/src/custom/${repository##*/}"
        gh repo clone "$repository" "$checkout" -- --quiet --depth 1
        prepare_custom_recipe "$repository" "$checkout" "$checkout"
        [[ -s $recipe_dir/PKGBUILD ]] || { echo "error: $repository has no PKGBUILD" >&2; return 1; }
        printf '%s %s\n' "$repository" "$recipe_revision"
    done < <(manifest_entries "$PACKAGES_DIR/custom.package") >"$repo_dir/custom-built"
    local name
    while IFS= read -r name; do
        printf 'owned/%s %s\n' "$name" "$(owned_revision "$name")"
    done < <(owned_pkgbuilds) >>"$repo_dir/custom-built"
}

# Unmounts the chroot and everything mounted in it. Every delete of
# the work directory comes after this, and stays on one file system as well, so
# it can never follow a mount into the host's /dev or /proc.
release_chroot() {
    local root="$work/root"
    # pacstrap leaves a gpg-agent serving the chroot's keyring, which keeps it busy.
    [[ -d $root/etc/pacman.d/gnupg ]] && sudo gpgconf --homedir "$root/etc/pacman.d/gnupg" --kill all
    while findmnt -rn -o TARGET | grep -q "^$root"; do
        sudo umount -R "$root"
    done
}

# A chroot, not a container: it lives in the work directory, so the build space
# comes from wherever that is instead of the root partition Docker writes to.
build_in_chroot() {
    step "Building AUR and own packages in a chroot (the long part)"
    local root="$work/root"
    mkdir -p "$root"
    # pacman checks free space per mount point and fails inside a chroot that is
    # a plain directory, so the chroot is made a mount point of its own.
    sudo mount --bind "$root" "$root"
    trap release_chroot EXIT
    # The logs are written as the user on purpose; only the chroot needs root.
    # shellcheck disable=SC2024
    sudo pacstrap -K "$root" base-devel git sudo >"$work/chroot.log" 2>&1 || {
        tail -30 "$work/chroot.log" >&2
        exit 1
    }
    sudo cp -r "$work/src" "$root/src"
    sudo install -m 755 "$here/build-in-chroot.sh" "$root/build.sh"
    sudo mkdir -p "$root/out"
    sudo chmod 777 "$root/out"
    # shellcheck disable=SC2024
    # systemd-nspawn, not arch-chroot: arch-chroot 32 runs the command in a new
    # PID namespace under the host's /proc, so /proc/<pid> names some other
    # process. GraalVM's native-image (the limine hooks) watches its parent
    # through /proc and exits 30 whenever that PID is free on the host.
    sudo systemd-nspawn --quiet --directory "$root" /build.sh >>"$work/chroot.log" 2>&1 || {
        tail -30 "$work/chroot.log" >&2
        exit 1
    }
    release_chroot
    sudo mv "$root"/out/*.pkg.tar.zst "$repo_dir/"
    # The rebuilds' revisions, so an installed system rebuilds only once its
    # libraries or Arch's version move on.
    cat "$root/out/rebuilt" >>"$repo_dir/custom-built"
    sudo chown -R "$(id -u):$(id -g)" "$repo_dir"
    verify_built
}

package_info() {
    local package
    for package in "$repo_dir"/*.pkg.tar.zst; do
        bsdtar -xOf "$package" .PKGINFO
    done
}

verify_built() {
    local -a missing
    mapfile -t missing < <(comm -23 <({ aur_packages; custom_packages; rebuild_packages; } | sort -u) \
        <(package_info | awk -F' = ' '$1 == "pkgname" { print $2 }' | sort -u))
    if ((${#missing[@]})); then
        echo "error: not built: ${missing[*]} (see $work/chroot.log)" >&2
        exit 1
    fi
}

# Prints the dependencies of the built packages that no built package provides;
# they come from the official repos with everything else.
built_package_dependencies() {
    package_info | awk -F' = ' '
        $1 == "pkgname" || $1 == "provides" { sub(/[<>=].*/, "", $2); provided[$2] = 1 }
        $1 == "depend" { sub(/[<>=].*/, "", $2); needed[$2] = 1 }
        END { for (name in needed) if (!(name in provided)) print name }'
}

download_official() {
    step "Downloading official packages with their dependencies"
    local -a targets hardware
    mapfile -t hardware < <(printf '%s\n' "$PACKAGES_DIR"/hardware/*.package)
    mapfile -t targets < <({
        echo base
        echo linux
        echo linux-firmware
        manifest_entries "$PACKAGES_DIR/arch.package" "${hardware[@]}" "$PACKAGES_DIR/boot/$BOOT.package"
        built_package_dependencies
    } | sort -u | grep -vxF -f <(rebuild_packages))
    mkdir -p "$work/pacman-db"
    # An empty package database: pacman then treats every dependency as missing
    # and downloads the full closure, not just what this machine lacks.
    # pacman downloads as the alpm user, which cannot enter a home directory;
    # the work directory usually sits in one.
    # shellcheck disable=SC2024
    sudo pacman -Syw --noconfirm --disable-sandbox --dbpath "$work/pacman-db" --cachedir "$repo_dir" \
        --logfile /dev/null "${targets[@]}" >"$work/pacman.log" 2>&1 || {
        tail -30 "$work/pacman.log" >&2
        exit 1
    }
    sudo chown -R "$(id -u):$(id -g)" "$repo_dir"
    rm -f "$repo_dir"/*.sig
    # The databases these packages came from: the installed system can search
    # and install packages before its first update syncs newer ones.
    mkdir -p "$repo_dir/sync"
    cp "$work"/pacman-db/sync/*.db "$repo_dir/sync/"
}

index_repo() {
    step "Indexing the repo"
    repo-add --quiet "$repo_dir/workspace.db.tar.gz" "$repo_dir"/*.pkg.tar.zst
    sudo rm -rf --one-file-system "$work"
    echo "$(find "$repo_dir" -name '*.pkg.tar.zst' | wc -l) packages, $(du -sh "$repo_dir" | cut -f1)"
}

checkpoint="$repo_dir.checkpoint"
key=${ISO_RESUME_KEY:-}
source "$here/checkpoints.sh"
if restore_stage indexed; then
    exit 0
elif ! restore_stage built; then
    rm -rf "$checkpoint"
    prepare_sources
    build_in_chroot
    save_stage built
fi
rm -rf "$checkpoint/indexed" "$checkpoint/indexed.sha"
download_official
index_repo
save_stage indexed
