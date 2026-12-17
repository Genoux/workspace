import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]

STUBS = {
    "sudo": '#!/bin/sh\n[ "$1" = "-n" ] && shift\nexec "$@"\n',
    # The test runs unprivileged, so ownership flags are dropped.
    "install": '#!/bin/sh\nargs=""\nwhile [ $# -gt 0 ]; do case "$1" in -o|-g) shift 2;; *) args="$args \'$1\'"; shift;; esac; done\neval exec /usr/bin/install $args\n',
    "systemctl": '#!/bin/sh\necho "systemctl $*" >> "$HOME/calls"\ncase "$*" in *is-enabled*) exit 1;; esac\n',
    "usermod": '#!/bin/sh\necho "usermod $*" >> "$HOME/calls"\n',
}


@pytest.fixture
def system(tmp_path):
    engine = tmp_path / "dotfiles"
    for directory in ("bin", "lib"):
        shutil.copytree(REPO / directory, engine / directory)
    modules = engine / "system"
    home = tmp_path / "home"
    home.mkdir()
    target = tmp_path / "target"
    target.mkdir()
    stubs = tmp_path / "stubs"
    stubs.mkdir()
    for name, body in STUBS.items():
        (stubs / name).write_text(body)
        (stubs / name).chmod(0o755)
    env = {"HOME": str(home), "USER": "tester", "PATH": f"{stubs}:{os.environ['PATH']}"}

    def module(name, files, conf=""):
        root = modules / name / "root"
        (modules / name).mkdir(parents=True, exist_ok=True)
        for path, content in files.items():
            (root / path.lstrip("/")).parent.mkdir(parents=True, exist_ok=True)
            (root / path.lstrip("/")).write_text(content)
        (modules / name / "module.conf").write_text(conf)

    def run(check=True):
        result = subprocess.run([str(engine / "bin/dotfiles"), "system", "--root", str(target)],
                                env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True)
        if check and result.returncode != 0:
            raise AssertionError(result.stderr)
        return result

    s = type("System", (), {})()
    s.module, s.run, s.target, s.home, s.modules = module, run, target, home, modules
    s.calls = lambda: (home / "calls").read_text().splitlines() if (home / "calls").exists() else []
    return s


def test_installs_files_and_enables_units_offline(system):
    system.module("keyd", {"/etc/keyd/default.conf": "a\n"}, "ENABLE=keyd.service\n")
    result = system.run()

    assert (system.target / "etc/keyd/default.conf").read_text() == "a\n"
    assert f"systemctl --root={system.target} enable keyd.service" in system.calls()
    assert "installed /etc/keyd/default.conf" in result.stderr
    assert "installed" not in system.run().stderr


def test_foreign_file_is_backed_up_before_replacing(system):
    existing = system.target / "etc/keyd/default.conf"
    existing.parent.mkdir(parents=True)
    existing.write_text("hand-made\n")
    system.module("keyd", {"/etc/keyd/default.conf": "ours\n"})

    system.run()

    backups = list((system.home / ".local/state/dotfiles/backups/system/etc/keyd").iterdir())
    assert [b.read_text() for b in backups] == ["hand-made\n"]
    assert existing.read_text() == "ours\n"


def test_dropped_files_are_removed_only_when_untouched(system):
    system.module("old", {"/etc/old/clean.conf": "x\n", "/etc/old/edited.conf": "y\n"})
    system.run()
    (system.target / "etc/old/edited.conf").write_text("changed by hand\n")
    shutil.rmtree(system.modules / "old")

    result = system.run()

    assert not (system.target / "etc/old/clean.conf").exists()
    assert (system.target / "etc/old/edited.conf").read_text() == "changed by hand\n"
    assert "was edited; left in place" in result.stderr


def test_when_gates_modules_by_host(system):
    system.module("tlp", {"/etc/tlp.d/x.conf": "x\n"}, "WHEN=FEATURES:tlp\n")
    system.run()
    assert not (system.target / "etc/tlp.d/x.conf").exists()

    (system.home / ".config/dotfiles").mkdir(parents=True)
    (system.home / ".config/dotfiles/host.conf").write_text("FEATURES=streaming tlp\n")
    system.run()
    assert (system.target / "etc/tlp.d/x.conf").exists()


def test_groups_join_inside_the_target(system):
    system.module("serial", {}, "GROUPS=uucp\n")
    system.run()
    assert f"usermod --root {system.target} -aG uucp tester" in system.calls()


def test_when_requires_every_condition(system):
    system.module("amd-power-save", {"/etc/modprobe.d/power-save.conf": "x\n"}, "WHEN=FEATURES:tlp GPU:amd\n")
    config = system.home / ".config/dotfiles"
    config.mkdir(parents=True)

    (config / "host.conf").write_text("GPU=amd\nFEATURES=streaming\n")
    system.run()
    assert not (system.target / "etc/modprobe.d/power-save.conf").exists()

    (config / "host.conf").write_text("GPU=amd\nFEATURES=tlp\n")
    system.run()
    assert (system.target / "etc/modprobe.d/power-save.conf").exists()


def test_changed_content_is_not_mistaken_for_a_dropped_file(system):
    system.module("zram", {"/etc/systemd/zram-generator.conf": "old\n"})
    system.run()
    (system.modules / "zram/root/etc/systemd/zram-generator.conf").write_text("new\n")

    result = system.run()

    assert (system.target / "etc/systemd/zram-generator.conf").read_text() == "new\n"
    assert "no longer managed" not in result.stderr


def test_hooks_run_with_the_target_and_a_failing_hook_does_not_stop_others(system):
    system.module("a-broken", {})
    (system.modules / "a-broken/hook.sh").write_text("exit 3\n")
    system.module("b-writer", {})
    (system.modules / "b-writer/hook.sh").write_text('echo "$TARGET_USER" > "$TARGET_ROOT/hook-ran"\n')

    result = system.run()

    assert "a-broken: hook.sh failed" in result.stderr
    assert (system.target / "hook-ran").read_text() == "tester\n"


@pytest.mark.parametrize("fstype", ["btrfs", "overlay"])
def test_snapshot_boot_skips_only_the_overlay_root_remount(tmp_path, fstype):
    etc = REPO / "system/initramfs/root/etc"
    hooks = (etc / "mkinitcpio.conf.d/10-dotfiles-hooks.conf").read_text()
    assert "btrfs-overlayfs snapshot-fstab" in hooks
    hook = etc / "initcpio/hooks/snapshot-fstab"
    assert os.access(hook, os.X_OK)
    assert os.access(etc / "initcpio/install/snapshot-fstab", os.X_OK)
    fstab = tmp_path / "etc/fstab"
    fstab.parent.mkdir()
    root = "UUID=abc\t/         \tbtrfs     \trw,noatime,subvol=/@ 0 0\n"
    other = (
        "# OLD / btrfs defaults 0 0\n"
        "UUID=abc /home btrfs rw,subvol=/@home 0 0\n"
        "UUID=def /boot vfat rw 0 2\n"
        "/swap/swapfile none swap defaults 0 0\n"
    )
    fstab.write_text(root + other)
    subprocess.run(
        [
            "sh", "-ec",
            'findmnt() { echo "$FSTYPE"; }; . "$1"; prepare_snapshot_fstab "$2"',
            "sh", hook, tmp_path,
        ],
        env={**os.environ, "FSTYPE": fstype},
        check=True,
    )
    assert fstab.read_text() == (other if fstype == "overlay" else root + other)
