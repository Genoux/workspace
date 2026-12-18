#!/bin/bash

prepare_custom_repos() {
    local dest=$1 repository checkout revision
    while IFS= read -r repository; do
        # The ISO is public: a private repo would publish its code there.
        if [[ $(gh repo view "$repository" --json isPrivate --jq .isPrivate) != false ]]; then
            echo "error: $repository is private or unreachable; custom.package must list public repos" >&2
            return 1
        fi
        checkout="$dest/${repository##*/}"
        gh repo clone "$repository" "$checkout" -- --quiet --depth 1 || return 1
        [[ -s $checkout/PKGBUILD ]] || { echo "error: $repository has no PKGBUILD" >&2; return 1; }
        revision="$(git -C "$checkout" rev-parse HEAD)" || return 1
        printf '%s %s\n' "$repository" "$revision"
    done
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

prepare_zsh() {
    local manifest=$1 cache=$2 dest=$3 name spec url commit out
    git init -q --bare "$cache"
    while IFS=: read -r name spec; do
        [[ -z $name || $name == \#* ]] && continue
        url=${spec%#*}
        commit=${spec##*#}
        if [[ ! $name =~ ^[a-z0-9-]+$ || ! $url =~ ^https://github\.com/[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+\.git$ ||
            ! $commit =~ ^[a-f0-9]{40}$ ]]; then
            echo "Invalid or unpinned Zsh source in $manifest: $name" >&2
            return 1
        fi
        out="$dest/custom/plugins/$name"
        [[ $name != ohmyzsh ]] || out=$dest
        git -C "$cache" cat-file -e "$commit^{commit}" 2>/dev/null ||
            git -C "$cache" fetch --quiet --no-tags --depth=1 "$url" "$commit"
        mkdir -p "$out"
        git -C "$cache" archive "$commit" | tar -xf - -C "$out"
        if [[ $name != ohmyzsh && ! -f $out/$name.plugin.zsh ]]; then
            echo "Missing Zsh plugin entry point for $name" >&2
            return 1
        fi
    done <"$manifest"
    [[ -f $dest/oh-my-zsh.sh ]] || { echo "Missing Oh My Zsh" >&2; return 1; }
}
