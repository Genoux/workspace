#!/bin/bash
set -euo pipefail
export LC_ALL=C
iso=$(realpath "${1:?usage: verify-payload.sh image.iso release source-repo}")
release=${2:?missing release}
repo=${3:?missing source repository}
installer=$(dirname "$(dirname "$(realpath "$0")")")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
    echo "ISO payload: $*" >&2
    exit 1
}

[[ $release =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}\.[0-9]+$ ]] || fail "invalid release $release"
expected=$(git -C "$repo" rev-parse --verify "refs/tags/$release^{tree}")

# ArchISO splits large files across extents. Read in place only if consecutive
# so the package repository never needs a second copy in tmpfs.
offset=$(xorriso -indev "$iso" -find /arch/x86_64/airootfs.sfs -exec report_lba |
    awk -F, '/^File data lba:/ {
        if (!count++) start = $2 + 0
        else if ($2 + 0 != end) exit 1
        end = $2 + $3
    }
    END { if (!count) exit 1; printf "%.0f\n", start * 2048 }') ||
    fail "missing or fragmented live filesystem"

unsquashfs -o "$offset" -ls "$iso" >"$tmp/files"
if grep -Eq '^squashfs-root/(root/\.ssh/|var/lib/iwd/|etc/systemd/system/[^/]+\.wants/sshd\.service$|etc/ssh/sshd_config\.d/10-archiso\.conf$)' "$tmp/files"; then
    fail "development access files found"
fi
for file in install.sh ui.sh start.sh logo.txt answers.example pacman-offline.conf; do
    unsquashfs -o "$offset" -cat "$iso" "root/installer/$file" |
        cmp -s "$installer/$file" - || fail "installer/$file differs from the builder"
done

unsquashfs -o "$offset" -cat "$iso" root/dotfiles.bundle >"$tmp/release.bundle"
git init --bare --quiet "$tmp/repo"
refs=$(git -C "$tmp/repo" bundle unbundle "$tmp/release.bundle")
commit=${refs%% *}
[[ $refs == "$commit HEAD"$'\n'"$commit refs/tags/$release" ]] || fail "expected only HEAD and tag $release"
[[ $(git -C "$tmp/repo" rev-list --count "$commit") == 1 ]] || fail "bundle includes repository history"
[[ $(git -C "$tmp/repo" rev-parse "$commit^{tree}") == "$expected" ]] || fail "bundle tree differs from $release"
echo "Verified installer and Workspace $release ($expected)"
