#!/bin/bash
# shellcheck disable=SC2154  # Paths and release key come from build-repo.sh.
# Keep hard-linked snapshots of the expensive stages. Never mix partial pacman
# downloads or an old index into the package set on retry.
stage_manifest() {
    (
        cd "$1" || exit 1
        find . -type l -printf '%p -> %l\n' | sort || exit 1
        find . -type f -print0 | sort -z | xargs -0 -r sha256sum
    )
}
save_stage() {
    [[ -n $key ]] || return 0
    mkdir -p "$checkpoint"
    cp -al "$repo_dir" "$checkpoint/$1"
    stage_manifest "$checkpoint/$1" >"$checkpoint/$1.sha.tmp"
    mv "$checkpoint/$1.sha.tmp" "$checkpoint/$1.sha"
    echo "$key" >"$checkpoint/key"
}

restore_stage() {
    [[ ${ISO_RESUME:-} == true && -n $key && -f $checkpoint/key &&
        $(<"$checkpoint/key") == "$key" && -s $checkpoint/$1.sha ]] || return 1
    if ! stage_manifest "$checkpoint/$1" | cmp -s - "$checkpoint/$1.sha"; then
        echo "Ignoring damaged $1 checkpoint" >&2
        return 1
    fi
    step "Resuming from $1"
    release_chroot || exit 1
    sudo rm -rf --one-file-system "$repo_dir" "$work" || exit 1
    cp -al "$checkpoint/$1" "$repo_dir" || exit 1
}
