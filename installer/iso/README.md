# Building and checking a Workspace ISO

From the repository root on Arch Linux, run `installer/iso/build.sh "$PWD"`.
The build uses the latest numeric release tag for the installed workspace and
the current checkout for the installer. It needs sudo, ArchISO and network access.
An authenticated GitHub CLI is needed only when the release lists GitHub
repositories in `packages/custom.package`. Verification uses
xorriso, squashfs-tools, QEMU for x86-64 and the edk2 OVMF firmware. KVM is preferred.

A successful build prints the path to the ISO. The image and its SHA-256
sidecar are under `$XDG_CACHE_HOME/dotfiles/iso/out` (default
`~/.cache/dotfiles/iso/out`). The optional `--dev` flag embeds local access
credentials. Keep development images private.

Release images use `workspace-<release>-x86_64.iso`. Test third-party app
changes by installing their packages in a disposable VM booted from the
standard image. Keep app test builds out of the ISO repository.

The ISO builder uses each listed GitHub package's upstream recipe. The
installer preinstalls those packages offline. Publish fixes and update the
recipe in the app's repository. With GitHub CLI signed in, `dotfiles update`
checks those recipes even on the same Workspace release. No ISO rebuild is
needed to deliver an app update.

Removing a repository from the manifest leaves existing installations alone.
If a user uninstalls a previously built app, automatic updates respect that
choice. An explicit `dotfiles custom` reinstalls listed apps.

## Retrying a failed build

Run `installer/iso/build.sh "$PWD" --resume` in the same cache. Add `--dev`
again if needed. The builder checks the release commit, package build scripts
and cached files before reusing the latest completed package stage. A failure
during official downloads can reuse compiled packages. A failure during image
creation or verification can reuse the indexed repository. An interruption
before compilation finishes requires another chroot build. A normal build
refreshes package inputs, including upstream repositories that may have changed
without a Workspace release.

Look in `repo.work/chroot.log`, `repo.work/pacman.log` or `build.log` under
the ISO cache for the failed stage. Failed image attempts stay in separate
`image.*` directories for inspection. Only verified images go into `out`.

## Checking the image

Run `installer/iso/verify.sh path/to/image.iso` to repeat the checks on an
image built with the guest readiness signal. The verifier checks an existing
checksum if present, inspects BIOS and UEFI boot entries, and boots a diskless,
networkless UEFI guest. The installer must signal that it reached language
selection within five minutes. The verifier checks that the image stayed
unchanged and writes a SHA-256 sidecar. Older images lack the signal.

Standard builds also check the installer files and embedded Workspace release
before booting. To repeat this check, use the same installer checkout as the
builder and supply the intended tag and its source repository. For example,
from the repository root with the ISO path in `image`, run

```sh
installer/iso/verify.sh "$image" --release 2026.12.13.2 "$PWD"
```

The filename includes the Workspace release tag from the Git bundle.
The installer includes pinned Oh My Zsh and plugin sources for offline use. The check compares the bundled tree with the specified local
tag, checks for a single commit and tag, and rejects the development image's
SSH and Wi-Fi setup. It reads the live filesystem without mounting it.
The checksum detects changes since it was written. It cannot authenticate an
image received with its checksum from an untrusted source.

## Installing in a VM

1. Create a UEFI guest with a new disposable disk. A 48 GiB disk, 8 GiB of
   RAM and six virtual CPUs worked for the encrypted installation test. Disconnect
   networking to exercise the offline package repository.
2. Boot the ISO. Choose the language and keyboard, skip Wi-Fi and check the
   disk model and size. **Install erases the entire selected disk.** Keep host
   disks and removable media detached from the VM.
3. Confirm the disposable disk, choose encryption and create the account.
   The account password also unlocks the disk. Enter the computer name and
   time zone, review the summary and choose **Install**.
4. Eject the ISO when installation finishes. Restart, unlock the disk and
   wait for Hyprland. Confirm the intended version with `dotfiles status`.
   Check `systemctl --failed`, `systemctl --user --failed` and
   `hyprctl configerrors`. Reboot once more with the ISO detached.

With the default keyd configuration, the physical Alt key sends Super to
Hyprland. Press Alt+Esc for Power, Alt+T for a terminal and Alt+L to lock.
The physical Super key handles application shortcuts.

The interactive installer detects the laptop profile from a battery named
`BAT*`. A typical VM gets the workstation profile. For a laptop simulation
use the installer's answers file with `ROLE=laptop` on a disposable guest.
Keep the file private because it contains the password.

## Checking snapshot recovery in QEMU

Use a disposable disk and the encrypted laptop profile. Boot from the installed
disk and unlock it. Run these commands inside the guest after the desktop starts.

```sh
echo before | sudo tee /etc/workspace-recovery-test
pre=$(sudo snapper -c root create -t pre -p -d recovery-test)
echo after | sudo tee /etc/workspace-recovery-test
echo persists > ~/workspace-home-test
sudo snapper -c root create -t post --pre-number "$pre" -d recovery-test
echo "Boot snapshot $pre"
```

Wait for the numbered entry in `/boot/limine.conf`. Reboot and tap an arrow
key as the firmware hands off to Limine. The hidden menu accepts input for
one second. Under **Arch Linux → Snapshots**, expand the pre-update snapshot
by number and boot its Linux entry. Check the following on that boot and
again after booting the normal Linux entry.

| Check | Pre-update snapshot | Normal boot |
| --- | --- | --- |
| `findmnt -no FSTYPE /` | `overlay` | `btrfs` |
| `cat /etc/workspace-recovery-test` | `before` | `after` |
| `cat ~/workspace-home-test` | `persists` | `persists` |
| `systemctl is-active systemd-remount-fs.service` | `active` | `active` |

Use a snapshot created after rebuilding the initramfs when checking a boot
hook change. Limine keeps the boot files associated with older snapshots.

### Testing a permanent restore

Use a second disposable copy of the powered-off test disk. A permanent
restore replaces the guest's root subvolume. Files in the separate home
subvolume, including the Workspace checkout, keep their current versions.

1. Boot the pre-update snapshot again. Confirm that `findmnt -no FSTYPE /`
   prints `overlay` and that the test file under `/etc` reads `before`.
2. Run `sudo limine-snapper-restore` in the guest. Confirm the snapshot
   number and the `replace` method, select `r`, and name the backup
   `before-recovery`.
3. After the tool reports success, reboot into the normal Linux entry.
   Check that the root is now `btrfs`, the system file reads `before`,
   and the home file still reads `persists`. Check `systemctl --failed`.
4. Find `before-recovery` in `sudo snapper -c root list`. Substitute its
   number for `N` in `sudo cat /.snapshots/N/snapshot/etc/workspace-recovery-test`.
   This backup should contain `after`.

## Checking a physical laptop

Use a spare laptop with the intended release installed. Record the model,
kernel, firmware, graphics driver, output scales and Workspace tag. Save open
work before testing sleep. Keep private identifiers out of shared reports.

| Test | What to verify |
| --- | --- |
| Power | Check `tlp-stat -s` on AC and battery. Record the power source, charge level and discharge rate after the same idle interval at a fixed brightness. Repeat with the same workload. |
| Lid | Undocked, closing the lid should lock the session on both AC and battery. Docked, the external display should remain usable. Check the active settings with `systemd-analyze cat-config systemd/logind.conf`. |
| Suspend | Note the selected mode in `/sys/power/mem_sleep`. Suspend from the power menu. Wake, check the lock screen, unlock and confirm the session survived. Check the kernel journal for suspend entry, exit and driver errors. |
| Radios | Before sleep, join a known network and connect a trusted headset and keyboard. After resume, verify connectivity, input and audio routing. Repeat with the headset out of range and a second trusted speaker available. |
| Gestures and keys | Swipe horizontally with three fingers to change workspace, up for overview and down for the special workspace. Test four-finger move and fullscreen, volume and brightness keys, and Alt+L with the default keyd mapping. |
| Dock | Attach and remove a display at a different scale. Open the launcher, overview and both panel layouts on each screen. Check focus, audio output and window placement after undocking. |
| Thermals | Compare temperatures, fan response and throttling at idle and during the same workload on AC and battery. Check that the machine cools down after the workload stops. |

For the suspend test, check the order of events after unlocking. On the test
machine, run

```sh
journalctl -b -o short-monotonic --no-pager |
    grep -E 'Wayland session got (un)?locked|inhibitor timeout|PM: suspend (entry|exit)'
hyprctl monitors -j | jq 'map({name, dpmsStatus, disabled})'
```

Look for a lock **before** suspend entry, a suspend exit and an unlock after
you entered the password. An inhibitor timeout means the system stopped
waiting for a pre-sleep task. Repeat without a Bluetooth adapter. Confirm
the lock screen is visible before typing anything.

## Recording a release candidate

Workspace currently uses `YYYY.MM.DD.N` tags. The existing release command
takes changelog entries from non-merge commit subjects since the previous
tag. Review those entries against the actual changes, especially migrations
and any recovery steps. Record the intended tag, builder revision, ISO hash,
test results and outstanding hardware issues together.

Suggested checks before leaving alpha include a verified standard ISO, a
clean offline install, an upgrade from the preceding release, an interrupted
upgrade followed by a successful retry, and both snapshot recovery tests.
Repeat those checks on the actual candidate. Include a physical laptop pass
and investigate any data loss, lock failure, failed boot or broken recovery
before recommending the image for everyday use.

## Remote access

At the final confirmation, choose **Install with SSH (keys only)** to start
OpenSSH on the installed machine at boot. Unattended installations use
`SSH=keys` for the same option. The default `Install` leaves the server off.
The SSH option disables root, password and keyboard-interactive login. Add
your own public key to `~/.ssh/authorized_keys` locally after signing in.
Standard images contain no authorized keys and leave the live USB closed.
