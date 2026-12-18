import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]

STUBS = {
    # sudo runs the command as the test user; `sudo -n true` keeps the keepalive happy.
    "sudo": '#!/bin/sh\ncase "$1" in -A|-n) shift;; esac\nexec "$@"\n',
    # Only "old-tool" counts as installed, so it is the one dropped package found.
    # -T reports every target missing; only "old-tool" counts as installed for -Q.
    "pacman": '#!/bin/sh\necho "pacman $*" >> "$HOME/calls"\nif [ "$1" = "-T" ]; then shift; printf "%s\\n" "$@"; exit 127; fi\n[ "$1" = "-Q" ] && [ "$2" != "old-tool" ] && exit 1\nexit 0\n',
    "yay": '#!/bin/sh\necho "yay $*" >> "$HOME/calls"\n[ "$1" = "--version" ] && exit 0\nexit "${YAY_EXIT:-0}"\n',
    "flatpak": '#!/bin/sh\necho "flatpak $*" >> "$HOME/calls"\n',
    "hyprctl": "#!/bin/sh\nexit 1\n",
    "curl": "#!/bin/sh\nexit 0\n",
    "checkupdates": "#!/bin/sh\nexit 2\n",
    # Logged out, so custom apps are skipped instead of cloned and built.
    "gh": "#!/bin/sh\nexit 1\n",
    "paccache": "#!/bin/sh\nexit 0\n",
    "makepkg": '#!/bin/sh\necho "makepkg $(basename "$PWD")" >> "$HOME/calls"\n',
    "systemctl": "#!/bin/sh\nexit 0\n",
    "gsettings": "#!/bin/sh\nexit 0\n",
    # The installed driver always matches the loaded one, whatever this machine runs.
    "modinfo": "#!/bin/sh\ncat /sys/module/nvidia/version 2>/dev/null\n",
    # KERNEL_RELEASE stands in for a kernel upgraded under the running one.
    "uname": '#!/bin/sh\n[ "$1" = "-r" ] && [ -n "$KERNEL_RELEASE" ] && { echo "$KERNEL_RELEASE"; exit 0; }\nexec /usr/bin/uname "$@"\n',
}


def git(cwd, *args):
    subprocess.run(["git", "-C", str(cwd), *args], check=True, capture_output=True, text=True)


@pytest.fixture
def system(tmp_path):
    source = tmp_path / "source"
    for directory in ("bin", "lib"):
        shutil.copytree(REPO / directory, source / directory)
    shutil.copytree(REPO / "defaults/gtk", source / "defaults/gtk")
    (source / "packages/hardware").mkdir(parents=True)
    (source / "packages/arch.package").write_text("base\n")
    (source / "packages/aur.package").write_text("some-aur-app\n")
    (source / "packages/custom.package").write_text("owner/flow\n")
    (source / "packages/zsh-plugins.package").write_text("")
    (source / "packages/hyprland-plugins.package").write_text("")
    (source / "system").mkdir()
    (source / "system/.gitkeep").write_text("")
    (source / "migrations").mkdir()
    (source / "migrations/.gitkeep").write_text("")
    (source / "seeds").mkdir()
    (source / "seeds/.gitkeep").write_text("")
    for name in ("links.conf", "units.conf"):
        (source / name).write_text("")
    (source / "settings.conf").write_text("org.gnome.desktop.interface  gtk-theme  'MacTahoe-Dark'\n")
    git(source, "init", "-q", "-b", "main")
    git(source, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "init")

    home = tmp_path / "home"
    stubs = tmp_path / "stubs"
    stubs.mkdir()
    for name, body in STUBS.items():
        (stubs / name).write_text(body)
        (stubs / name).chmod(0o755)
    # The theme step is a no-op when the pinned version is already recorded.
    tag = (REPO / "defaults/gtk/mactahoe.conf").read_text().split("TAG=")[1].split()[0]
    options = (REPO / "defaults/gtk/mactahoe.conf").read_text().split("OPTIONS=")[1].strip()
    (home / ".local/state/dotfiles").mkdir(parents=True)
    (home / ".local/state/dotfiles/gtk-theme").write_text(f"{tag} {options}\n")
    (home / ".config/gtk-4.0").mkdir(parents=True)
    (home / ".config/gtk-4.0/gtk-Dark.css").write_text("")
    (home / ".themes/MacTahoe-Dark/gtk-3.0").mkdir(parents=True)
    (home / ".themes/MacTahoe-Dark/gtk-3.0/gtk.css").write_text("")
    # An existing oh-my-zsh checkout, so the plugins step never reaches the network.
    ohmyzsh = home / ".oh-my-zsh"
    ohmyzsh.mkdir()
    git(ohmyzsh, "init", "-q")

    env = {"HOME": str(home), "USER": "tester", "PATH": f"{stubs}:{os.environ['PATH']}", "GIT_CONFIG_GLOBAL": "/dev/null"}

    def release(tag, change=None, notes=None):
        if change:
            change(source)
        git(source, "add", "-A")
        git(source, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", tag)
        git(source, "-c", "user.name=t", "-c", "user.email=t@t", "tag", "-a", tag, "-m", tag,
            *(["-m", notes] if notes else []))
        git(source, "push", "-q", "--tags", str(tmp_path / "origin.git"), "main")

    def update(*args, check=True, extra_env=None):
        result = subprocess.run(
            [str(home / ".local/share/dotfiles/bin/dotfiles"), "update", "--on-battery", *args],
            env={**env, **(extra_env or {})}, stdin=subprocess.DEVNULL, capture_output=True, text=True,
        )
        result.output = result.stdout + result.stderr
        if check and result.returncode != 0:
            raise AssertionError(f"exit {result.returncode}\n{result.output}")
        return result

    def check_updates(*args, expected=0):
        result = subprocess.run(
            [str(clone / "bin/dotfiles"), "check", *args], env=env, capture_output=True, text=True,
        )
        assert result.returncode == expected, result.stderr
        return result.stdout, json.loads((home / ".local/state/dotfiles/check.json").read_text())

    subprocess.run(["git", "init", "-q", "--bare", str(tmp_path / "origin.git")], check=True)
    release("2026.01.01.1")
    clone = home / ".local/share/dotfiles-release"
    subprocess.run(["git", "clone", "-q", str(tmp_path / "origin.git"), str(clone)], check=True, env=env)
    git(clone, "checkout", "-q", "--detach", "2026.01.01.1")
    subprocess.run([str(clone / "bin/dotfiles"), "dev", "off"], check=True, env=env, capture_output=True)

    system_ = type("System", (), {})()
    system_.home, system_.clone, system_.release, system_.update = home, clone, release, update
    system_.check_updates = check_updates
    system_.calls = lambda: (home / "calls").read_text().splitlines()
    return system_


def described(clone):
    return subprocess.run(["git", "-C", str(clone), "describe", "--tags"], capture_output=True, text=True).stdout.strip()


def test_iso_tag_stays_on_the_installed_commit_until_update(system):
    clone = system.clone
    git(clone, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "--allow-empty", "-m", "ISO bundle")
    git(clone, "tag", "-f", "2026.01.01.1")
    for _ in range(2):
        _, state = system.check_updates()
        assert state["current"] == state["latest"] == "2026.01.01.1"
        assert not state["release_available"]
        assert state["warning"] is None
    system.release("2026.01.02.1", notes="- fix: a new release")
    assert system.check_updates()[1]["release_available"]
    system.update()
    assert described(clone) == "2026.01.02.1"


def test_first_online_retries_and_includes_skipped_releases(system, tmp_path):
    system.release("2026.01.02.1", notes="- fix(audio): restore output")
    system.release("2026.01.03.1", notes="- feat: review changes")
    notify = tmp_path / "stubs/notify-send"
    notify.write_text('#!/bin/sh\necho "$*" >> "$HOME/notifications"\n')
    notify.chmod(0o755)
    origin = tmp_path / "origin.git"
    offline = origin.rename(tmp_path / "offline.git")
    _, state = system.check_updates("--first-online", expected=75)
    assert state["warning"] == "Could not check Workspace"
    offline.rename(origin)
    _, state = system.check_updates("--first-online")
    assert state["current"] == "2026.01.01.1"
    assert state["latest"] == "2026.01.03.1"
    assert state["release_notes"] == (
        "2026.01.03.1\n- feat: review changes\n\n2026.01.02.1\n- fix(audio): restore output"
    )
    system.release("2026.01.04.1")
    assert system.check_updates("--first-online") == ("", state)
    assert len((system.home / "notifications").read_text().splitlines()) == 1
    assert system.check_updates()[1]["latest"] == "2026.01.04.1"


def test_graphical_update_reports_progress_across_checkout_and_auth_failure(system, tmp_path):
    notify = tmp_path / "stubs/systemd-notify"
    notify.write_text('#!/bin/sh\necho "$1" >> "$HOME/progress"\n')
    notify.chmod(0o755)
    sudo = tmp_path / "stubs/sudo"
    sudo.write_text('#!/bin/sh\n[ "$1" != -A ] || exit 1\nexit 2\n')
    env = {"WORKSPACE_GRAPHICAL_UPDATE": "1"}
    progress = system.home / "progress"
    assert system.update(check=False, extra_env=env).returncode != 0
    assert "authentication failed" in progress.read_text()
    progress.write_text("")
    sudo.write_text(STUBS["sudo"])
    system.release("2026.01.02.1")
    system.update(extra_env=env)
    lines = progress.read_text().splitlines()
    assert [line.split()[0] for line in lines] == [f"--status={i}/12" for i in range(1, 13)]
    assert "Done: 2026.01.02.1" in lines[-1]


def test_check_reports_unreachable_sources_and_recovers(system, tmp_path):
    origin = tmp_path / "origin.git"
    offline = origin.rename(tmp_path / "offline.git")
    (tmp_path / "stubs/checkupdates").write_text("#!/bin/sh\nexit 1\n")
    yay = tmp_path / "stubs/yay"
    yay.write_text("#!/bin/sh\necho 'request failed' >&2\nexit 1\n")

    output, state = system.check_updates()
    assert "up to date" not in output
    assert state["warning"] == "Could not check Workspace, Arch packages, AUR packages"
    assert state["packages_pending"] == 0

    offline.rename(origin)
    (tmp_path / "stubs/checkupdates").write_text(STUBS["checkupdates"])
    yay.write_text("#!/bin/sh\nexit 1\n")
    output, state = system.check_updates()
    assert "up to date" in output
    assert state["warning"] is None


def test_partial_check_keeps_known_updates(system, tmp_path):
    system.release("2026.01.02.1")
    (tmp_path / "stubs/checkupdates").write_text("#!/bin/sh\necho 'app 1 -> 2'\n")
    (tmp_path / "stubs/yay").write_text("#!/bin/sh\necho 'request failed' >&2\nexit 1\n")

    output, state = system.check_updates()
    assert "2026.01.02.1" in output
    assert state["release_available"] is True
    assert state["packages_pending"] == 1
    assert state["warning"] == "Could not check AUR packages"


def test_package_only_update_is_not_reported_as_current(system, tmp_path):
    (tmp_path / "stubs/yay").write_text("#!/bin/sh\necho 'app 1 -> 2'\n")
    output, state = system.check_updates()
    assert "up to date" not in output
    assert state["packages_pending"] == 1
    assert state["warning"] is None


def add_migration(name, body):
    def change(source):
        (source / "migrations" / name).write_text(body)
    return change


def test_update_moves_to_the_newest_tag_and_runs_stage_two_from_it(system):
    def new_code(source):
        script = source / "bin/dotfiles-update"
        script.write_text(script.read_text().replace('step "Packages"', 'step "Packages from 2026.01.02.1"'))
        add_migration("1700000000-new.sh", 'touch "$HOME/new-migration-ran"\n')(source)

    system.release("2026.01.02.1", new_code)

    result = system.update()

    assert described(system.clone) == "2026.01.02.1"
    assert "Packages from 2026.01.02.1" in result.output
    assert (system.home / "new-migration-ran").exists()
    state = json.loads((system.home / ".local/state/dotfiles/update.json").read_text())
    assert state["version"] == "2026.01.02.1" and state["warning"] is None
    check = json.loads((system.home / ".local/state/dotfiles/check.json").read_text())
    assert check["current"] == check["latest"] == "2026.01.02.1"
    assert check["release_available"] is False


def test_aur_upgrades_never_touch_custom_packages(system):
    system.update()
    yay_calls = [call for call in system.calls() if call.startswith("yay ") and " -S" in call]
    assert yay_calls and all("--ignore flow" in call for call in yay_calls)


def test_app_update_does_not_require_a_workspace_release(system, tmp_path):
    stubs = tmp_path / "stubs"
    (stubs / "gh").write_text('#!/bin/sh\ntest "$1 $2" = "auth status"\n')
    checkout = system.home / ".cache/dotfiles/custom/owner/flow"
    (checkout / ".git").mkdir(parents=True)
    (checkout / "PKGBUILD").write_text("pkgver=2\n")
    record = system.home / ".local/state/dotfiles/custom-built"
    record.write_text("owner/flow previous\n")
    git_stub = stubs / "git"
    git_stub.write_text("""#!/bin/sh
if [ "$2" = "$HOME/.cache/dotfiles/custom/owner/flow" ]; then
    case "$3" in
        pull) exit 0 ;;
        rev-parse) echo updated; exit 0 ;;
    esac
fi
exec /usr/bin/git "$@"
""")
    git_stub.chmod(0o755)
    pacman = stubs / "pacman"
    pacman.write_text('#!/bin/sh\n[ "$1 $2" = "-Q flow" ] && exit 0\n' + STUBS["pacman"])

    version = described(system.clone)
    system.update()
    system.update()
    assert described(system.clone) == version
    assert record.read_text() == "owner/flow updated\n"
    assert system.calls().count("makepkg flow") == 1


def test_retired_custom_app_is_left_installed_without_aur_takeover(system, tmp_path):
    record = system.home / ".local/state/dotfiles/custom-built"
    record.write_text("owner/old-tool abc123\nrebuild/base 1.0\n")
    system.release("2026.01.02.1", lambda source: (source / "packages/custom.package").write_text(""))
    system.update()
    calls = system.calls()
    upgrades = [call for call in calls if call.startswith("yay ") and " -S" in call]
    assert upgrades and all("--ignore old-tool" in call for call in upgrades)
    assert not any(call.startswith(("makepkg ", "pacman -R")) for call in calls)
    (tmp_path / "stubs/yay").write_text("#!/bin/sh\necho 'old-tool 1 -> 2'\n")
    assert system.check_updates()[1]["packages_pending"] == 0


def test_check_excludes_aur_names_managed_by_workspace(system, tmp_path):
    owned = system.clone / "packages/pkgbuilds/wl-screenrec"
    owned.mkdir(parents=True)
    (owned / "PKGBUILD").touch()
    yay = tmp_path / "stubs/yay"
    yay.write_text("#!/bin/sh\necho 'wl-screenrec 1 -> 2'\necho 'flow 2 -> 3'\n")
    output, state = system.check_updates()
    assert state["packages_pending"] == 0
    assert state["warning"] is None
    assert "up to date" in output

    yay.write_text(yay.read_text() + "echo 'flow-tools 1 -> 2'\n")
    (tmp_path / "stubs/checkupdates").write_text("#!/bin/sh\necho 'base 1 -> 2'\n")
    assert system.check_updates()[1]["packages_pending"] == 2


def test_owned_recipes_build_without_github_and_yay_ignores_them(system):
    def add_recipe(source):
        (source / "packages/pkgbuilds/owned-font").mkdir(parents=True)
        (source / "packages/pkgbuilds/owned-font/PKGBUILD").write_text("pkgname=owned-font\n")

    system.release("2026.01.02.1", add_recipe)
    system.update()

    calls = system.calls()
    assert "makepkg owned-font" in calls
    yay_calls = [call for call in calls if call.startswith("yay ") and " -S" in call]
    assert yay_calls and all("--ignore flow,owned-font" in call for call in yay_calls)


def test_aur_failure_is_a_warning_not_a_failed_update(system):
    result = system.update(extra_env={"YAY_EXIT": "1"})

    state = json.loads((system.home / ".local/state/dotfiles/update.json").read_text())
    assert "AUR packages failed" in state["warning"]
    assert "with warnings" in result.output


def test_a_kernel_upgraded_under_the_running_one_asks_for_a_reboot(system):
    result = system.update(extra_env={"KERNEL_RELEASE": "0.0.0-replaced"})

    state = json.loads((system.home / ".local/state/dotfiles/update.json").read_text())
    assert "reboot" in state["warning"]
    assert "with warnings" in result.output


def test_failed_migration_stops_the_update_and_a_fixed_release_resumes(system):
    system.release("2026.01.02.1", add_migration("1700000000-broken.sh", "false\n"))

    failed = system.update(check=False)

    assert failed.returncode != 0
    assert "update stopped" in failed.output
    assert not (system.home / ".local/state/dotfiles/update.json").exists()

    system.release("2026.01.03.1", add_migration("1700000000-broken.sh", 'touch "$HOME/fixed"\n'))
    system.update()
    assert (system.home / "fixed").exists()
    assert described(system.clone) == "2026.01.03.1"


def test_dropped_packages_are_reported_not_removed(system):
    system.update()
    (system.home / ".local/state/dotfiles/packages-managed").write_text("base\nflow\nold-tool\nsome-aur-app\n")

    result = system.update()

    assert "still installed: old-tool" in result.output
    assert not any(call.startswith("pacman -Rns") for call in system.calls())


def enable_snapshots(system):
    config = system.home / ".config/dotfiles/host.conf"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text("FEATURES=snapshots\n")
    stub = system.home.parent / "stubs/snapper"
    stub.write_text("""#!/bin/bash
echo "snapper $*" >> "$HOME/calls"
case $3 in
    get-config) test -f "$HOME/configured" ;;
    create-config) touch "$HOME/configured" ;;
    set-config) exit 0 ;;
    create)
        if [[ ${FAIL_SNAPSHOT:-} == "$5" ]]; then exit 1; fi
        if [[ $5 == pre ]]; then echo 41; else echo 42; fi ;;
esac
""")
    stub.chmod(0o755)
    hook = system.clone / "system/snapper/hook.sh"
    hook.parent.mkdir()
    shutil.copy(REPO / "system/snapper/hook.sh", hook)


def test_first_update_configures_snapper_and_pairs_snapshots(system):
    enable_snapshots(system)
    system.update()
    calls = system.calls()
    setup = calls.index("snapper -c root create-config /")
    pre = next(i for i, c in enumerate(calls) if "create --type pre" in c)
    upgrade = next(i for i, c in enumerate(calls) if c.startswith("pacman "))
    post = next(i for i, c in enumerate(calls) if "create --type post" in c)
    assert setup < pre < upgrade < post
    assert "--pre-number 41" in calls[post]


def test_pre_snapshot_failure_preserves_checkout_and_retries(system):
    enable_snapshots(system)
    system.release("2026.01.02.1")
    failed = system.update(check=False, extra_env={"FAIL_SNAPSHOT": "pre"})
    assert failed.returncode != 0
    assert "pre-update root snapshot" in failed.output
    assert described(system.clone) == "2026.01.01.1"
    assert not any(c.startswith("pacman ") for c in system.calls())
    system.update()
    assert described(system.clone) == "2026.01.02.1"


def test_post_snapshot_failure_records_recovery_point(system):
    enable_snapshots(system)
    system.update(extra_env={"FAIL_SNAPSHOT": "post"})
    state = json.loads((system.home / ".local/state/dotfiles/update.json").read_text())
    assert "pre-update root snapshot #41" in state["warning"]


def test_interrupted_migration_retries_without_repeating_completed_steps(system):
    enable_snapshots(system)

    def migrations(source):
        add_migration("1700000000-first.sh", 'echo first >> "$HOME/runs"\n')(source)
        add_migration("1700000001-interrupted.sh", """
if [[ ! -e $HOME/retry ]]; then
    touch "$HOME/retry"
    kill -TERM "$$"
fi
echo second >> "$HOME/runs"
""")(source)

    system.release("2026.01.02.1", migrations)
    failed = system.update(check=False)
    assert failed.returncode != 0
    assert "Pre-update root snapshot #41" in failed.output
    assert not any("create --type post" in c for c in system.calls())
    system.update()
    assert (system.home / "runs").read_text().splitlines() == ["first", "second"]
