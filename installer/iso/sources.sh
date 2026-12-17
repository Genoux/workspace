#!/bin/bash
# Offhand 0.8.1 omitted this file from its binary archive. The checkout
# containing the recipe also contains the rule, at the recorded revision.
# shellcheck disable=SC2016
prepare_offhand() {
    local recipe=$1
    if grep -qx 'pkgver=0.8.1' "$recipe/PKGBUILD" &&
        grep -Fq '$srcdir/$srcname/packaging/70-offhand.rules' "$recipe/PKGBUILD"; then
        test -s "$recipe/packaging/70-offhand.rules" || return 1
        sed -i 's|$srcdir/$srcname/packaging/70-offhand.rules|$startdir/packaging/70-offhand.rules|' "$recipe/PKGBUILD"
    fi
}

# Use the AUR recipe's own pinned digest. Never execute its PKGBUILD on the host.
prepare_icons() {
    local recipe=$1 cache=$2 yay=$3 url digest file candidate
    url=$(awk '$1=="source" {print $3}' "$recipe/.SRCINFO")
    digest=$(awk '$1=="sha256sums" {print $3}' "$recipe/.SRCINFO")
    url=${url#https://ghfast.top/}
    [[ $url =~ ^https://github\.com/vinceliuice/MacTahoe-icon-theme/archive/refs/tags/([0-9-]+\.tar\.gz)$ &&
        $digest =~ ^[a-f0-9]{64}$ ]] || { echo "Unexpected MacTahoe recipe" >&2; return 1; }
    file=${url##*/}
    mkdir -p "$cache"
    for candidate in "$cache/$digest" "$yay/$file"; do
        if [[ -f $candidate ]] && [[ $(sha256sum <"$candidate") == "$digest  -" ]]; then
            cp "$candidate" "$recipe/$file"
            break
        fi
    done
    if [[ ! -f $recipe/$file ]]; then
        curl --retry 3 -fsSL "$url" -o "$recipe/$file"
    fi
    (cd "$recipe" && echo "$digest  $file" | sha256sum -c -) || return 1
    cp "$recipe/$file" "$cache/$digest.tmp"
    mv "$cache/$digest.tmp" "$cache/$digest"
}
