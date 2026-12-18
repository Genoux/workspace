PACKAGES_DIR="$DOTFILES_PATH/packages"
MANAGED_PACKAGES="$DOTFILES_STATE/packages-managed"

# One package per line; `#` starts a comment, blank lines are ignored.
manifest_entries() {
    local file line
    for file in "$@"; do
        [[ -f $file ]] || continue
        while IFS= read -r line || [[ -n $line ]]; do
            line="${line%%#*}"
            line="${line//[[:space:]]/}"
            # Not `[[ ]] && printf`: on a blank or comment last line that returns 1,
            # and set -e then ends the caller without a message.
            if [[ -n $line ]]; then printf '%s\n' "$line"; fi
        done <"$file"
    done
}

# Hardware manifests are picked by host.conf, never by detection at update time.
hardware_manifests() {
    local gpu cpu
    gpu="$(host_value GPU)"
    cpu="$(host_value CPU)"
    [[ -z $gpu ]] || printf '%s\n' "$PACKAGES_DIR/hardware/$gpu.package"
    [[ -z $cpu ]] || printf '%s\n' "$PACKAGES_DIR/hardware/$cpu-ucode.package"
}

# The boot stack follows host.conf BOOT. The installer and the ISO repo set BOOT
# themselves: they always lay out Limine, before any host.conf exists.
boot_manifest() {
    local boot="${BOOT:-$(host_value BOOT)}"
    [[ -z $boot ]] || printf '%s\n' "$PACKAGES_DIR/boot/$boot$1.package"
}

official_packages() {
    local -a manifests
    mapfile -t manifests < <(hardware_manifests; boot_manifest "")
    manifest_entries "$PACKAGES_DIR/arch.package" "${manifests[@]}" | sort -u
}

aur_packages() {
    local -a manifests
    mapfile -t manifests < <(boot_manifest -aur)
    manifest_entries "$PACKAGES_DIR/aur.package" "${manifests[@]}" | sort -u
}

# Recipes kept in packages/pkgbuilds/<name>/, built from this repo.
owned_pkgbuilds() {
    local recipe
    for recipe in "$PACKAGES_DIR"/pkgbuilds/*/PKGBUILD; do
        if [[ -f $recipe ]]; then
            basename "$(dirname "$recipe")"
        fi
    done
}

# An owned recipe has no commit of its own; its content is the revision.
owned_revision() {
    (cd "$PACKAGES_DIR/pkgbuilds/$1" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-40)
}

# packages/swaps.package entries this machine still needs: the replaced
# package is installed and its replacement is not.
pending_swaps() {
    local replacement replaced
    [[ -f $PACKAGES_DIR/swaps.package ]] || return 0
    while read -r replacement replaced; do
        if pacman -Q "$replaced" &>/dev/null && ! pacman -Q "$replacement" &>/dev/null; then
            printf '%s\n' "$replacement"
        fi
    done < <(sed -e 's/#.*//' "$PACKAGES_DIR/swaps.package" | grep -v '^[[:space:]]*$' || true)
}

# packages/rebuild.package lines, "<package> <library>...", comments dropped.
rebuild_entries() {
    [[ -f $PACKAGES_DIR/rebuild.package ]] || return 0
    sed -e 's/#.*//' -e 's/[[:space:]]\+/ /g' -e 's/^ //' -e 's/ $//' "$PACKAGES_DIR/rebuild.package" | grep -v '^$' || true
}

rebuild_packages() {
    rebuild_entries | cut -d' ' -f1
}

# Where dotfiles-custom builds a rebuild: Arch's recipe, with the sources it
# downloaded beside it.
rebuild_directory() {
    printf '%s/dotfiles/custom/rebuild/%s\n' "${XDG_CACHE_HOME:-$HOME/.cache}" "$1"
}

# What a rebuild is made from: Arch's version of the package, then the installed
# version of each library it must match. Any change makes the build stale.
rebuild_revision() {
    local name="$1" library
    shift
    pacman -Si "$name" | awk -F' *: ' '$1 == "Version" { printf "%s", $2; exit }'
    for library in "$@"; do
        printf ' %s' "$(pacman -Q "$library" | cut -d' ' -f2)"
    done
}

# Everything built here rather than by yay: custom.package repos (the package is
# assumed to carry the repo name) and the owned recipes.
custom_packages() {
    {
        manifest_entries "$PACKAGES_DIR/custom.package" | while IFS= read -r repo; do
            printf '%s\n' "${repo##*/}"
        done
        owned_pkgbuilds
    } | sort -u
}

# A retired GitHub app can still be installed. An AUR package with the same
# name must not take it over when it disappears from the manifest.
aur_exclusions() {
    local repo package
    {
        custom_packages
        if [[ -f $DOTFILES_STATE/custom-built ]]; then
            while read -r repo _; do
                [[ $repo == */* && $repo != rebuild/* && $repo != owned/* ]] || continue
                package=${repo##*/}
                if pacman -Q "$package" &>/dev/null; then
                    printf '%s\n' "$package"
                fi
            done <"$DOTFILES_STATE/custom-built"
        fi
    } | sort -u
}

managed_packages() {
    { official_packages; aur_packages; custom_packages; } | sort -u
}

# Packages an earlier update managed that no manifest lists any more and that are
# still installed. Never removed automatically.
dropped_packages() {
    [[ -f $MANAGED_PACKAGES ]] || return 0
    comm -23 "$MANAGED_PACKAGES" <(managed_packages) | while IFS= read -r package; do
        pacman -Q "$package" &>/dev/null && printf '%s\n' "$package"
    done
}

record_managed_packages() {
    mkdir -p "$DOTFILES_STATE"
    managed_packages >"$MANAGED_PACKAGES"
}
