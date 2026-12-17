#!/bin/bash
# Boot without network, writable disks or access to the user's existing VM.
set -euo pipefail
iso=$(realpath "${1:?usage: verify.sh image.iso}")
cd "$(dirname "$iso")"
name=${iso##*/}
tmp=$(mktemp -d)
# shellcheck disable=SC2329
cleanup() {
    if [[ -n ${pid:-} ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" || true
    fi
    rm -rf "$tmp"
}
trap cleanup EXIT
sha256sum -- "$name" >"$tmp/hash"
if [[ -f $name.sha256 ]] && ! cmp -s "$tmp/hash" "$name.sha256"; then
    echo "Checksum mismatch for $name" >&2
    exit 1
fi
xorriso -indev "$iso" -report_el_torito plain >"$tmp/catalog"
for platform in BIOS UEFI; do
    grep -Eq "boot img .* $platform +y " "$tmp/catalog"
done
cp /usr/share/edk2/x64/OVMF_VARS.4m.fd "$tmp/vars"
qemu-system-x86_64 -machine accel=kvm:tcg -m 4096 -smp 2 -display none -nic none -no-reboot \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd \
    -drive "if=pflash,format=raw,file=$tmp/vars" -cdrom "$iso" -boot d \
    -device virtio-serial -chardev "file,id=test,path=$tmp/result" \
    -device virtserialport,chardev=test,name=workspace.test &
pid=$!
for ((i=0; i<300; i++)); do
    if grep -qx installer-ready "$tmp/result" 2>/dev/null; then
        sha256sum -c "$tmp/hash"
        if [[ ! -f $name.sha256 ]]; then
            cp "$tmp/hash" "$name.sha256"
        fi
        echo "UEFI boot reached the installer"
        exit 0
    fi
    kill -0 "$pid" || break
    sleep 1
done
echo "Installer did not report ready" >&2
exit 1
