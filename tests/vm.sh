#!/bin/bash
# Test VM for the installer: UEFI (OVMF), KVM, a 40 GiB virtio disk (/dev/vda in
# the guest), SSH forwarded to localhost:2222. State lives on disk, not in /tmp.
# Usage: [VM_WINDOW=1] [VM_GPU=1] vm.sh iso <file> | disk | screenshot <png> | stop | reset
set -euo pipefail

dir="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/vm"
disk="$dir/disk.qcow2"
vars="$dir/OVMF_VARS.4m.fd"
monitor="$dir/monitor.sock"
mkdir -p "$dir"

running() { [[ -S $monitor ]] && pgrep -f "qemu-system-x86_64.*$dir" >/dev/null; }

monitor_command() {
    printf '%s\n' "$1" | socat - "UNIX-CONNECT:$monitor" >/dev/null
}

start() {
    running && {
        echo "vm.sh: already running" >&2
        exit 1
    }
    [[ -f $disk ]] || qemu-img create -q -f qcow2 "$disk" 40G
    [[ -f $vars ]] || cp /usr/share/edk2/x64/OVMF_VARS.4m.fd "$vars"
    qemu-system-x86_64 -name dotfiles-test -enable-kvm -cpu host -smp 4 -m 6144 \
        -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd \
        -drive "if=pflash,format=raw,file=$vars" \
        -drive "file=$disk,if=none,id=disk0,format=qcow2" -device virtio-blk-pci,drive=disk0,bootindex=1 \
        -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2222-:22 \
        "${graphics[@]}" -serial "file:$dir/serial.log" \
        -monitor "unix:$monitor,server,nowait" "$@" &
    disown
}

# VM_WINDOW=1 opens the VM screen in a window (needs qemu-ui-gtk); default headless.
display=(-display none)
[[ -n ${VM_WINDOW:-} ]] && display=(-display "gtk,zoom-to-fit=on")
# VM_GPU=1 renders the guest on this machine's GPU (virgl) in that window, so
# animations run at real speed: the default emulated card draws everything on
# the CPU, slow enough to misjudge any transition. Its screendumps come from the
# card's memory, so record the window instead.
graphics=(-vga std)
if [[ -n ${VM_GPU:-} ]]; then
    graphics=(-device virtio-vga-gl)
    display=(-display "gtk,gl=on,zoom-to-fit=on")
fi

case ${1:-} in
iso) start "${display[@]}" -drive "file=${2:?usage: vm.sh iso <file>},media=cdrom,if=none,id=cd0,readonly=on" -device ide-cd,drive=cd0,bootindex=0 ;;
disk) start "${display[@]}" ;;
screenshot)
    monitor_command "screendump $dir/screen.ppm"
    sleep 1
    magick "$dir/screen.ppm" "${2:?usage: vm.sh screenshot <png>}"
    ;;
stop) running && monitor_command quit || true ;;
reset)
    running && monitor_command quit || true
    rm -f "$disk" "$vars" "$dir/serial.log"
    ;;
*) sed -n 2,4p "$0" >&2 && exit 1 ;;
esac
