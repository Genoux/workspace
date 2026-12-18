#!/bin/bash
# Installs Arch plus the dotfiles onto one whole disk, from the live ISO, as root.
# Usage: install.sh <answers file>
#
# The answers file is KEY=value lines (see answers.example). It is the only
# input: this script asks nothing, so the question UI stays a separate layer and
# the same answers reproduce the same machine.
set -euo pipefail

answers="${1:?usage: install.sh <answers file>}"
target=/mnt
# Only the package repo on the ISO (iso/build-repo.sh): the install needs no network.
offline_conf="$(dirname "$(readlink -f "$0")")/pacman-offline.conf"
mount_options=compress=zstd:1,noatime

step() { printf '\n==> %s\n' "$*"; }
die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}
trap 'printf "\nerror: the install stopped at line %s; the disk may be half written, so rerun the installer from the start.\n" "$LINENO" >&2' ERR

answer() {
    local key value
    while IFS='=' read -r key value; do
        [[ $key == "$1" ]] && { printf '%s\n' "$value"; return 0; }
    done <"$answers"
    [[ $# -ge 2 ]] && { printf '%s\n' "$2"; return 0; }
    die "the answers file has no $1"
}

DISK="$(answer DISK)"
CONFIRM_WIPE="$(answer CONFIRM_WIPE)"
HOSTNAME_="$(answer HOSTNAME)"
USERNAME="$(answer USERNAME)"
PASSWORD="$(answer PASSWORD)"
ROLE="$(answer ROLE)"
TIMEZONE="$(answer TIMEZONE UTC)"
KEYMAP="$(answer KEYMAP us)"
LOCALE="$(answer LOCALE en_US.UTF-8)"
ENCRYPT="$(answer ENCRYPT yes)"
SSH="$(answer SSH off)"
DOTFILES_SOURCE="$(answer DOTFILES_SOURCE)"
DOTFILES_ORIGIN="$(answer DOTFILES_ORIGIN "$DOTFILES_SOURCE")"
EXTRA_PACKAGES="$(answer EXTRA_PACKAGES "")"
# Read by lib/packages.sh and written to host.conf: every install boots Limine.
BOOT=limine

# An install stopped partway (a crash, a closed window) leaves its own target
# mounted and its root unlocked, and every retry would then refuse the disk.
# Only this script's mount point, and its mapping when it sits on this disk:
# anything else mounted from the disk still stops the install in preflight.
release_previous_attempt() {
    if mountpoint -q "$target"; then
        umount -R "$target" || die "an earlier install is still mounted at $target and could not be unmounted"
    fi
    if [[ -e /dev/mapper/root && $(cryptsetup status root | awk '$1 == "device:" { print $2 }') == "$DISK"* ]]; then
        cryptsetup close root || die "an earlier install left $DISK unlocked and it could not be closed"
    fi
}

preflight() {
    step "Checking the answers and the machine"
    [[ $EUID -eq 0 ]] || die "run as root from the live ISO"
    [[ -d /sys/firmware/efi ]] || die "the machine did not boot in UEFI mode; Limine is installed for UEFI only"
    [[ -b $DISK && $(lsblk -dno TYPE "$DISK") == disk ]] || die "$DISK is not a whole disk"
    [[ $CONFIRM_WIPE == "$DISK" ]] || die "CONFIRM_WIPE must repeat the disk path ($DISK); nothing was touched"
    [[ $USERNAME =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid user name: $USERNAME"
    [[ -f /usr/share/zoneinfo/$TIMEZONE ]] || die "unknown time zone: $TIMEZONE"
    [[ $ROLE == laptop || $ROLE == workstation ]] || die "ROLE must be laptop or workstation"
    [[ $SSH == off || $SSH == keys ]] || die "SSH must be off or keys"
    release_previous_attempt
    findmnt -rno SOURCE | grep -q "^$DISK" && die "$DISK has mounted partitions; unmount them first"
    [[ -f /opt/workspace-repo/workspace.db ]] || die "no package repo on this ISO; build it with installer/iso/build.sh"
    return 0
}

detect_hardware() {
    CPU=amd
    grep -q GenuineIntel /proc/cpuinfo && CPU=intel
    # PCI vendor ids of display controllers (class 03xx), not names: a name
    # match on "ATI" also hit "Corporation". NVIDIA wins over an AMD iGPU.
    local vendors
    vendors="$(lspci -n | awk '$2 ~ /^03/ { split($3, id, ":"); print id[1] }')"
    case $vendors in
    *10de*) GPU=nvidia ;;
    *1002*) GPU=amd ;;
    *8086*) GPU=intel ;;
    # A VM's virtual adapter needs no driver package.
    *) GPU=generic ;;
    esac
    echo "cpu: $CPU, gpu: $GPU"
}

partition_path() {
    lsblk -lnpo PATH,PARTN "$DISK" | awk -v n="$1" '$2 == n { print $1 }'
}

partition() {
    step "Partitioning $DISK (everything on it is erased)"
    sgdisk --zap-all "$DISK" >/dev/null
    sgdisk -n1:0:+1G -t1:ef00 -c1:ESP -n2:0:0 -t2:8300 -c2:arch "$DISK" >/dev/null
    partprobe "$DISK"
    udevadm settle
    ESP="$(partition_path 1)"
    ROOT_PARTITION="$(partition_path 2)"
    [[ -b $ESP && -b $ROOT_PARTITION ]] || die "partitions did not appear on $DISK"
    mkfs.fat -F 32 -n ESP "$ESP" >/dev/null
    ROOT="$ROOT_PARTITION"
    if [[ $ENCRYPT == yes ]]; then
        # The user's password unlocks the disk too: one password, as Omarchy does.
        printf '%s' "$PASSWORD" | cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$ROOT_PARTITION"
        printf '%s' "$PASSWORD" | cryptsetup open --key-file - "$ROOT_PARTITION" root
        ROOT=/dev/mapper/root
    fi
    mkfs.btrfs -f -L arch "$ROOT" >/dev/null
}

# Half the RAM, 4 to 16 GiB. zram (half the RAM, compressed) is used first, so
# the swapfile only catches overflow; no hibernation, which would need one as
# large as the RAM plus a resume offset on the kernel command line.
swap_gib() {
    awk '/^MemTotal:/ { half = int($2 / 2097152); print (half < 4 ? 4 : half > 16 ? 16 : half) }' /proc/meminfo
}

create_subvolumes() {
    step "Creating btrfs subvolumes"
    mount "$ROOT" "$target"
    local subvolume
    for subvolume in @ @home @log @pkg @swap; do
        btrfs subvolume create "$target/$subvolume" >/dev/null
    done
    umount "$target"

    mount -o "subvol=@,$mount_options" "$ROOT" "$target"
    mkdir -p "$target"/{boot,home,var/log,var/cache/pacman/pkg,swap}
    mount -o "subvol=@home,$mount_options" "$ROOT" "$target/home"
    mount -o "subvol=@log,$mount_options" "$ROOT" "$target/var/log"
    mount -o "subvol=@pkg,$mount_options" "$ROOT" "$target/var/cache/pacman/pkg"
    # No compression or copy-on-write: a swapfile on btrfs needs both off.
    mount -o subvol=@swap,noatime "$ROOT" "$target/swap"
    mount -o umask=0077 "$ESP" "$target/boot"
    btrfs filesystem mkswapfile --size "$(swap_gib)g" "$target/swap/swapfile" >/dev/null
}

fetch_dotfiles() {
    step "Fetching the dotfiles"
    DOTFILES_STAGING="$(mktemp -d)"
    git clone --quiet "$DOTFILES_SOURCE" "$DOTFILES_STAGING/dotfiles"
    RELEASE="$(git -C "$DOTFILES_STAGING/dotfiles" tag -l '[0-9]*' --sort=-v:refname | sed -n 1p)"
    [[ -n $RELEASE ]] || die "$DOTFILES_SOURCE has no release tag"
    git -C "$DOTFILES_STAGING/dotfiles" checkout --quiet --detach "$RELEASE"
    echo "release $RELEASE"
    # The release's own manifest readers, so the installer reads manifests exactly
    # like `dotfiles update` does.
    DOTFILES_PATH="$DOTFILES_STAGING/dotfiles"
    DOTFILES_STATE="$DOTFILES_STAGING/state"
    # shellcheck source=../lib/packages.sh
    source "$DOTFILES_PATH/lib/packages.sh"
}

install_packages() {
    step "Installing packages"
    # Read by the initramfs build that the kernel package triggers.
    mkdir -p "$target/etc"
    echo "KEYMAP=$KEYMAP" >"$target/etc/vconsole.conf"
    local -a packages extra
    mapfile -t packages < <(manifest_entries "$PACKAGES_DIR/arch.package" \
        "$PACKAGES_DIR/hardware/$GPU.package" "$PACKAGES_DIR/hardware/$CPU-ucode.package" \
        "$PACKAGES_DIR/boot/$BOOT.package")
    read -r -a extra <<<"$EXTRA_PACKAGES"
    pacstrap -C "$offline_conf" -K "$target" base linux linux-firmware "${packages[@]}" "${extra[@]}"
}

# The installed system updates from Arch's mirrors, never from the ISO's repo.
configure_pacman() {
    sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$target/etc/pacman.conf"
    {
        # shellcheck disable=SC2016 # pacman expands $repo and $arch itself
        echo 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch'
        grep '^Server' /etc/pacman.d/mirrorlist || true
    } >"$target/etc/pacman.d/mirrorlist"
    # pacstrap -C synced only the offline repo; these are the official databases
    # the ISO's packages came from, so searching works before the first update.
    cp /opt/workspace-repo/sync/*.db "$target/var/lib/pacman/sync/"
}

# The kernel arguments that find the root file system, unlocking it first when
# it is encrypted (the encrypt hook in the initramfs reads cryptdevice=).
root_device() {
    if [[ $ENCRYPT == yes ]]; then
        echo "cryptdevice=UUID=$(blkid -s UUID -o value "$ROOT_PARTITION"):root root=/dev/mapper/root"
    else
        echo "root=UUID=$(blkid -s UUID -o value "$ROOT")"
    fi
}

configure_system() {
    step "Configuring the system"
    configure_pacman
    genfstab -U "$target" >>"$target/etc/fstab"
    echo "/swap/swapfile none swap defaults 0 0" >>"$target/etc/fstab"

    ln -sf "/usr/share/zoneinfo/$TIMEZONE" "$target/etc/localtime"
    arch-chroot "$target" hwclock --systohc
    sed -i "s/^#\\($LOCALE .*\\)/\\1/" "$target/etc/locale.gen"
    arch-chroot "$target" locale-gen >/dev/null
    echo "LANG=$LOCALE" >"$target/etc/locale.conf"
    echo "$HOSTNAME_" >"$target/etc/hostname"
    # The Wi-Fi network the live system joined, so the first boot is online too.
    if compgen -G '/var/lib/iwd/*.psk' >/dev/null; then
        install -d -m 700 "$target/var/lib/iwd"
        install -m 600 /var/lib/iwd/*.psk "$target/var/lib/iwd/"
    fi
    # limine-mkinitcpio-hook files kernels under the machine id, empty until set.
    arch-chroot "$target" systemd-machine-id-setup >/dev/null
    # Read by mkinitcpio and by limine-mkinitcpio-hook for every boot entry.
    echo "$(root_device) rootflags=subvol=@ rw rootfstype=btrfs quiet splash loglevel=3" >"$target/etc/kernel/cmdline"

    arch-chroot "$target" useradd -m -G wheel -s /usr/bin/zsh "$USERNAME"
    printf '%s:%s\n' "$USERNAME" "$PASSWORD" | arch-chroot "$target" chpasswd
    echo '%wheel ALL=(ALL:ALL) ALL' >"$target/etc/sudoers.d/10-wheel"
    chmod 440 "$target/etc/sudoers.d/10-wheel"
}

# Installed after the user and the kernel command line exist: the greeter and
# limine-mkinitcpio-hook configure themselves from both when they install.
install_prebuilt() {
    step "Installing AUR and own packages"
    local -a packages
    mapfile -t packages < <({ aur_packages; custom_packages; } | sort -u)
    pacstrap -C "$offline_conf" "$target" "${packages[@]}"
}

install_dotfiles() {
    step "Installing the dotfiles release $RELEASE"
    local home="$target/home/$USERNAME"
    local release="$home/.local/share/dotfiles-release"
    mkdir -p "$home/.local/share" "$home/.config/dotfiles" "$home/.local/state/dotfiles/migrations"
    git clone --quiet "$DOTFILES_STAGING/dotfiles" "$release"
    git -C "$release" remote set-url origin "$DOTFILES_ORIGIN"
    git -C "$release" checkout --quiet --detach "$RELEASE"
    ln -sfn "/home/$USERNAME/.local/share/dotfiles-release" "$home/.local/share/dotfiles"

    # An encrypted disk logs the user in once it is unlocked (system/autologin).
    local extra_features=""
    [[ $ENCRYPT == yes ]] && extra_features=" autologin"
    {
        grep -v '^#' "$release/hosts/$ROLE.conf" | grep -v -e '^GPU=' -e '^CPU=' |
            sed "s/^FEATURES=.*/&$extra_features/"
        echo "GPU=$GPU"
        echo "CPU=$CPU"
        echo "BOOT=$BOOT"
    } >"$home/.config/dotfiles/host.conf"

    # A fresh install starts at the current state: no migration ever runs here.
    local migration
    for migration in "$release"/migrations/*.sh; do
        [[ -e $migration ]] && touch "$home/.local/state/dotfiles/migrations/$(basename "$migration")"
    done
    mkdir -p "$home"/{Desktop,Documents,Downloads,Music,Pictures,Videos,Templates,Public}
    # The prebuilt custom apps count as built, so updates keep them until they change.
    cp /opt/workspace-repo/custom-built "$home/.local/state/dotfiles/custom-built"
    # dotfiles-theme takes the pinned GTK theme from this cache before the network.
    mkdir -p "$home/.cache/dotfiles"
    cp /opt/workspace-sources/MacTahoe-gtk-theme-*.tar.gz "$home/.cache/dotfiles/"

    if grep -q workspace-zsh "$release/defaults/zsh/zshrc"; then
        cp -a /opt/workspace-sources/zsh "$home/.local/share/workspace-zsh"
    fi
    HOME="$home" USER="$USERNAME" "$release/bin/dotfiles-system" --root "$target"
    arch-chroot "$target" chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"
    local bin="/home/$USERNAME/.local/share/dotfiles/bin"
    # The chroot has no session bus; a private one lets gsettings write the
    # desktop settings now instead of at the first login.
    as_user dbus-run-session "$bin/dotfiles" apply
    # shellcheck disable=SC2016 # The positional parameter belongs to bash in the chroot.
    as_user bash -c 'source "$1/lib/core.sh"; source "$1/lib/packages.sh"; record_managed_packages' bash "${bin%/bin}"
    as_user "$bin/dotfiles-theme"
    # The first wallpaper and its theme exist before the first login: the
    # terminal and the shell read the generated colors the moment they start.
    as_user "$bin/system-wallpaper" "/home/$USERNAME/.local/share/dotfiles/assets/wallpapers/wave-monochrome.jpg"
}

# arch-chroot 32 runs in a new PID namespace but keeps the live system's /proc,
# so /proc/<pid> names a host process. MacTahoe's installer checks
# /proc/<pid> before killing its spinner and failed on any machine where that
# number belonged to a host process; --mount-proc gives the namespace its own.
as_user() {
    arch-chroot "$target" unshare --pid --fork --mount-proc sudo -u "$USERNAME" -H "$@"
}

build_initramfs() {
    step "Building the initramfs"
    # Not mkinitcpio -P: it rebuilds /boot/initramfs-linux.img, which Limine
    # never boots; Limine's copy under the machine id is limine-mkinitcpio's.
    arch-chroot "$target" limine-mkinitcpio >/dev/null
    # The hooks come from a dotfiles module, not from here: a module that stops
    # applying would otherwise only show at the first boot, as a disk that is
    # never unlocked.
    [[ $ENCRYPT == yes ]] || return 0
    local initramfs
    for initramfs in "$target"/boot/"$(cat "$target/etc/machine-id")"/*/initramfs; do
        lsinitcpio "$initramfs" | grep -x 'hooks/encrypt' >/dev/null ||
            die "the initramfs cannot unlock the disk: no encrypt hook in ${initramfs#"$target"}"
    done
}

install_bootloader() {
    step "Installing Limine"
    # limine-mkinitcpio-hook, installed with the prebuilt packages, deploys Limine
    # and writes limine.conf with its snapshot menu.
    [[ -f $target/boot/limine.conf && -f $target/boot/EFI/limine/limine_x64.efi ]] ||
        die "limine-mkinitcpio-hook did not install Limine"
    # Straight to the splash: quiet hides the menu, and a key pressed within the
    # one-second timeout still opens it, for booting a snapshot.
    sed -i '/^\(timeout\|quiet\):/d; 1i timeout: 1\nquiet: yes' "$target/boot/limine.conf"
    # The removable-media path too: some firmware ignores NVRAM entries.
    mkdir -p "$target/boot/EFI/BOOT"
    cp "$target/boot/EFI/limine/limine_x64.efi" "$target/boot/EFI/BOOT/BOOTX64.EFI"
    # Firmware often keeps the install media ahead of the new entry, so the
    # restart would boot the installer again; BootNext wins over that order once.
    # Matched by this ESP: an earlier install leaves its own Limine entry behind.
    local entry
    entry="$(efibootmgr | awk -v esp="$(lsblk -no PARTUUID "$ESP")" '
        index(tolower($0), tolower(esp)) && tolower($0) ~ /\\efi\\limine\\limine_x64\.efi/ { print substr($1, 5, 4); exit }')"
    [[ -z $entry ]] || efibootmgr --quiet --bootnext "$entry"
}

configure_ssh() {
    [[ $SSH == keys ]] || return 0
    install -d -m 755 "$target/etc/ssh/sshd_config.d"
    cat >"$target/etc/ssh/sshd_config.d/00-workspace.conf" <<'CONFIG'
PermitRootLogin no
AuthenticationMethods publickey
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
CONFIG
    arch-chroot "$target" systemctl enable sshd.service
}

# Only a --dev ISO carries a key for root (build.sh): the installed system then
# accepts the same key for the user over SSH, so a test VM can be driven
# without its screen. A release ISO has no key and skips this.
authorize_dev_key() {
    [[ -f /root/.ssh/authorized_keys ]] || return 0
    step "Authorizing the dev SSH key (dev ISO)"
    install -D -m 600 /root/.ssh/authorized_keys "$target/home/$USERNAME/.ssh/authorized_keys"
    arch-chroot "$target" chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.ssh"
    chmod 700 "$target/home/$USERNAME/.ssh"
    arch-chroot "$target" systemctl enable sshd.service >/dev/null 2>&1
}

main() {
    preflight
    detect_hardware
    fetch_dotfiles
    partition
    create_subvolumes
    install_packages
    configure_system
    install_prebuilt
    install_dotfiles
    configure_ssh
    authorize_dev_key
    build_initramfs
    install_bootloader
    # The ESP is vfat: until it is unmounted its writes can sit in the page cache,
    # and a hard reset after "Done" then boots a disk with no bootloader.
    umount -R "$target"
    [[ $ENCRYPT == yes ]] && cryptsetup close root
    step "Done. Remove the install media and reboot."
}

main
