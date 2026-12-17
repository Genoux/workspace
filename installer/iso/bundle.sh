#!/bin/bash
set -euo pipefail
flat=$(realpath "${1:?missing extracted release}")
release=${2:?missing release}
bundle=$(realpath -m "${3:?missing output bundle}")
[[ -d $flat && ! -e $flat/.git && $release =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}\.[0-9]+$ ]] || exit 1

git -C "$flat" init --quiet --initial-branch=release
# The source archive already excludes untracked files. Global ignore rules
# on the build machine must not remove tracked files from the release.
git -C "$flat" add --force --all
GIT_AUTHOR_NAME=Workspace GIT_AUTHOR_EMAIL=release@workspace.invalid \
    GIT_COMMITTER_NAME=Workspace GIT_COMMITTER_EMAIL=release@workspace.invalid \
    git -C "$flat" -c commit.gpgsign=false commit --quiet --message "build(iso): bundle workspace $release"
git -C "$flat" tag "$release"
git -C "$flat" bundle create --quiet "$bundle" HEAD "refs/tags/$release"
