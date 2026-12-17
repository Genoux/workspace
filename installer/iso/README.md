# Building and checking a Workspace ISO

From the repository root on Arch Linux, run `installer/iso/build.sh "$PWD"`.
The build uses the latest numeric release tag for the installed workspace and
the current checkout for the installer. It needs sudo, ArchISO, an authenticated
GitHub CLI for the custom repositories, and network access. Verification uses
xorriso, QEMU for x86-64 and the edk2 OVMF firmware. KVM is preferred.

A successful build prints the path to the ISO. The image and its SHA-256
sidecar are under `$XDG_CACHE_HOME/dotfiles/iso/out` (default
`~/.cache/dotfiles/iso/out`). The optional `--dev` flag embeds local access
credentials. Keep development images private.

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

This smoke test stops before any installation. A full install, first boot and
hardware checks remain separate tests.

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

Wait for the numbered entry in `/boot/limine.conf`. Reboot and select it under
**Arch Linux → Snapshots** in Limine. Check the following on that boot and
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
