import fcntl
import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]


@pytest.fixture
def engine(tmp_path):
    root = tmp_path / "dotfiles"
    for directory in ("bin", "lib"):
        shutil.copytree(REPO / directory, root / directory)
    (root / "migrations").mkdir()
    (root / "seeds").mkdir()
    (root / "links.conf").write_text("# comment\n.config/app  app\n")
    (root / "units.conf").write_text("# comment\nalways.service\nstream.service  streaming\n")
    (root / "settings.conf").write_text("# comment\norg.test  icon-theme  'Dark Icons'\n")

    home = tmp_path / "home"
    home.mkdir()
    stubs = tmp_path / "stubs"
    stubs.mkdir()
    gsettings = stubs / "gsettings"
    gsettings.write_text(
        '#!/bin/sh\n'
        'store="$HOME/gsettings.store"\n'
        'touch "$store"\n'
        'if [ "$1" = get ]; then grep "^$2 $3 " "$store" | tail -n 1 | cut -d" " -f3-; exit 0; fi\n'
        'echo "$*" >> "$HOME/gsettings.writes"\n'
        'echo "$2 $3 $4" >> "$store"\n'
    )
    gsettings.chmod(0o755)
    systemctl = stubs / "systemctl"
    systemctl.write_text(
        '#!/bin/sh\n'
        'echo "$*" >> "$HOME/systemctl.calls"\n'
        'if [ "$2" = "is-enabled" ]; then grep -qx -- "--user enable $4" "$HOME/systemctl.calls"; exit; fi\n'
        'printf "%s" "$FAILED_UNITS"\n'
    )
    systemctl.chmod(0o755)

    env = {
        "HOME": str(home),
        "PATH": f"{stubs}:{os.environ['PATH']}",
        "FAILED_UNITS": "",
        # A session bus, so apply writes settings; the installer case drops it.
        "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent",
        "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
    }

    def run(*args, check=True, extra_env=None):
        result = subprocess.run(
            [str(root / "bin" / "dotfiles"), *args],
            env={**env, **(extra_env or {})},
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
        )
        if check and result.returncode != 0:
            raise AssertionError(f"exit {result.returncode}\n{result.stderr}")
        return result

    run.root = root
    run.home = home
    return run


def add_migration(engine, name, body):
    path = engine.root / "migrations" / name
    path.write_text(body)
    return path


def test_unknown_command_fails_and_help_lists_commands(engine):
    result = engine("nope", check=False)
    assert result.returncode == 1
    assert "unknown command" in result.stderr
    help_text = engine("help").stdout
    for command in ("dev", "migrate", "status"):
        assert command in help_text


def test_command_names_cannot_escape_bin(engine):
    assert engine("../lib/core", check=False).returncode == 1


def test_migrations_run_once_in_order(engine):
    log = engine.home / "order"
    add_migration(engine, "1000000002-second.sh", f"echo second >> {log}\n")
    add_migration(engine, "1000000001-first.sh", f"echo first >> {log}\n")

    assert engine("migrate", "--pending").stdout.split() == ["1000000001-first.sh", "1000000002-second.sh"]
    engine("migrate")
    engine("migrate")

    assert log.read_text().split() == ["first", "second"]
    assert engine("migrate", "--pending").stdout == ""


def test_failed_migration_stops_the_run_and_resumes_after_fix(engine):
    log = engine.home / "order"
    add_migration(engine, "1000000001-ok.sh", f"echo ok >> {log}\n")
    broken = add_migration(engine, "1000000002-broken.sh", "false\n")
    add_migration(engine, "1000000003-later.sh", f"echo later >> {log}\n")

    result = engine("migrate", check=False)
    assert result.returncode == 1
    assert "1000000002-broken.sh failed" in result.stderr
    assert log.read_text().split() == ["ok"]
    assert engine("migrate", "--pending").stdout.split() == ["1000000002-broken.sh", "1000000003-later.sh"]

    broken.write_text("true\n")
    engine("migrate")
    assert log.read_text().split() == ["ok", "later"]


def test_migration_fails_on_unset_variable(engine):
    add_migration(engine, "1000000001-typo.sh", 'echo "$UNDEFINED_VARIABLE"\n')
    assert engine("migrate", check=False).returncode == 1


def test_migration_gets_its_own_backup_dir(engine):
    add_migration(engine, "1000000001-backup.sh", 'echo "$MIGRATION_BACKUP_DIR" > "$HOME/backup-dir"\n')
    engine("migrate")
    assert (engine.home / "backup-dir").read_text().strip().endswith("dotfiles/backups/1000000001-backup")


def test_concurrent_command_is_rejected(engine):
    state = engine.home / ".local/state/dotfiles"
    state.mkdir(parents=True)
    add_migration(engine, "1000000001-noop.sh", "true\n")
    with open(state / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        result = engine("migrate", check=False)
    assert result.returncode == 1
    assert "another dotfiles command is running" in result.stderr


def test_status_json_without_host(engine):
    add_migration(engine, "1000000001-pending.sh", "true\n")
    status = json.loads(engine("status", "--json").stdout)

    assert status["mode"] == "none"
    assert status["path"] is None
    assert status["host"] is None
    assert status["migrations_pending"] == ["1000000001-pending.sh"]
    assert status["failed_units"] == {"system": [], "user": []}
    assert status["disk"]["root_free_bytes"] > 0
    assert status["update"] is None


def test_status_reads_host_conf_and_failed_units(engine):
    config = engine.home / ".config/dotfiles"
    config.mkdir(parents=True)
    (config / "host.conf").write_text("# comment\nROLE=laptop\nGPU=amd\nCPU=amd\nROLE=workstation\n")

    status = json.loads(engine("status", "--json", extra_env={"FAILED_UNITS": "broken.service loaded failed failed Broken\n"}).stdout)

    assert status["host"] == {"role": "workstation", "gpu": "amd", "cpu": "amd"}
    assert status["failed_units"]["system"] == ["broken.service"]


def test_status_reports_unknown_when_systemd_is_unreachable(engine, tmp_path):
    failing = tmp_path / "failing"
    failing.mkdir()
    (failing / "systemctl").write_text("#!/bin/sh\nexit 1\n")
    (failing / "systemctl").chmod(0o755)

    status = json.loads(engine("status", "--json", extra_env={"PATH": f"{failing}:{os.environ['PATH']}"}).stdout)
    assert status["failed_units"] == {"system": None, "user": None}


def test_status_human_output(engine):
    output = engine("status").stdout
    assert "Host        not configured" in output
    assert "Update      never updated" in output
    assert "Backup      never" in output


def test_dev_points_the_link_at_a_checkout(engine):
    link = engine.home / ".local/share/dotfiles"

    engine("dev", str(engine.root))

    assert link.is_symlink() and link.resolve() == engine.root
    assert engine("dev").stdout.strip() == f"dev: {engine.root}"
    status = json.loads(engine("status", "--json").stdout)
    assert (status["mode"], status["path"]) == ("dev", str(engine.root))


def test_dev_off_points_the_link_at_the_release_clone(engine):
    release = engine.home / ".local/share/dotfiles-release"
    assert engine("dev", "off", check=False).returncode == 1

    shutil.copytree(engine.root, release)
    engine("dev", str(engine.root))
    engine("dev", "off")

    assert (engine.home / ".local/share/dotfiles").resolve() == release
    assert engine("dev").stdout.startswith("managed: ")


def test_dev_rejects_non_checkouts_and_real_directories(engine, tmp_path):
    not_a_checkout = tmp_path / "empty"
    not_a_checkout.mkdir()
    assert engine("dev", str(not_a_checkout), check=False).returncode == 1

    (engine.home / ".local/share/dotfiles").mkdir(parents=True)
    result = engine("dev", str(engine.root), check=False)
    assert result.returncode == 1
    assert "real directory" in result.stderr


def test_dev_without_a_link_reports_none(engine):
    assert engine("dev").stdout.startswith("none: ")


def seed(engine, relative, content):
    path = engine.root / "seeds" / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)


def test_apply_requires_the_install_link(engine):
    result = engine("apply", check=False)
    assert result.returncode == 1
    assert "dotfiles dev" in result.stderr


def test_apply_links_through_the_stable_path_and_seeds_once(engine):
    seed(engine, ".config/hypr/hyprland.lua", "stub\n")
    engine("dev", str(engine.root))

    first = engine("apply")
    second = engine("apply")

    link = engine.home / ".config/app"
    assert os.readlink(link) == str(engine.home / ".local/share/dotfiles/app")
    assert (engine.home / ".config/hypr/hyprland.lua").read_text() == "stub\n"
    assert "linked" in first.stderr and "seeded" in first.stderr
    assert second.stderr == ""


def test_apply_never_overwrites_user_files(engine):
    seed(engine, ".config/hypr/userprefs.lua", "default\n")
    user_file = engine.home / ".config/hypr/userprefs.lua"
    user_file.parent.mkdir(parents=True)
    user_file.write_text("mine\n")
    engine("dev", str(engine.root))

    engine("apply")

    assert user_file.read_text() == "mine\n"


def test_apply_reports_conflicts_but_applies_everything_else(engine):
    seed(engine, ".config/a.conf", "a\n")
    seed(engine, ".config/broken.conf", "b\n")
    occupied = engine.home / ".config/app"
    occupied.mkdir(parents=True)
    (occupied / "keep").write_text("keep\n")
    (engine.home / ".config/broken.conf").symlink_to(engine.home / "gone")
    engine("dev", str(engine.root))

    result = engine("apply", check=False)

    assert result.returncode == 1
    assert "2 item(s) need attention" in result.stderr
    assert (occupied / "keep").read_text() == "keep\n"
    assert (engine.home / ".config/broken.conf").is_symlink()
    assert (engine.home / ".config/a.conf").read_text() == "a\n"


def test_apply_removes_links_dropped_from_links_conf(engine):
    engine("dev", str(engine.root))
    (engine.root / "links.conf").write_text(".config/app  app\n.config/old  old\n")
    engine("apply")
    user_replaced = engine.home / ".config/app"

    (engine.root / "links.conf").write_text("")
    user_replaced.unlink()
    user_replaced.write_text("mine\n")
    result = engine("apply")

    assert not (engine.home / ".config/old").is_symlink()
    assert "removed stale link" in result.stderr
    assert user_replaced.read_text() == "mine\n"


def enabled_units(engine):
    calls = (engine.home / "systemctl.calls").read_text().splitlines()
    return [call.split()[-1] for call in calls if call.startswith("--user enable")]


def test_apply_enables_units_only_for_host_features(engine):
    engine("dev", str(engine.root))
    engine("apply")
    assert enabled_units(engine) == ["always.service"]

    config = engine.home / ".config/dotfiles"
    config.mkdir(parents=True)
    (config / "host.conf").write_text("FEATURES=tlp streaming\n")
    (engine.home / "systemctl.calls").unlink()
    engine("apply")
    assert enabled_units(engine) == ["always.service", "stream.service"]


def test_apply_writes_settings_only_when_they_differ(engine):
    engine("dev", str(engine.root))

    engine("apply")
    engine("apply")

    writes = (engine.home / "gsettings.writes").read_text().splitlines()
    assert writes == ["set org.test icon-theme 'Dark Icons'"]


def test_apply_skips_settings_without_a_session_bus(engine):
    engine("dev", str(engine.root))

    result = engine("apply", extra_env={"DBUS_SESSION_BUS_ADDRESS": ""})

    assert "applied at the next login" in result.stderr
    assert not (engine.home / "gsettings.writes").exists()


def test_every_command_in_bin_is_executable():
    # A missing exec bit fails silently where the shell launches it (autostart,
    # the shell panel); system-update shipped that way once.
    not_executable = [path.name for path in (REPO / "bin").iterdir() if not os.access(path, os.X_OK)]
    assert not_executable == []


@pytest.mark.skipif(not shutil.which("systemctl"), reason="needs systemd")
def test_apply_enables_units_before_first_login(engine):
    (engine.home.parent / "stubs/systemctl").unlink()
    (engine.root / "links.conf").write_text(".local/share/systemd/user defaults/systemd/user\n")
    shutil.copytree(REPO / "defaults/systemd/user", engine.root / "defaults/systemd/user")
    shutil.copy(REPO / "units.conf", engine.root)
    engine("dev", str(engine.root))
    engine("apply")
    wants = engine.home / ".config/systemd/user"
    for target, unit in (("timers", "dotfiles-check.timer"), ("default", "bluetooth-auto-switch.service")):
        link = wants / f"{target}.target.wants" / unit
        assert link.resolve(strict=True) == engine.root / "defaults/systemd/user" / unit
    assert engine("apply").stderr == ""
