import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]

STUBS = {
    # sudo runs the command as the test user; `sudo -n true` keeps the keepalive happy.
    "sudo": '#!/bin/sh\n[ "$1" = "-n" ] && shift\nexec "$@"\n',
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

    env = {"HOME": str(home), "PATH": f"{stubs}:{os.environ['PATH']}", "GIT_CONFIG_GLOBAL": "/dev/null"}

    def release(tag, change=None):
        if change:
            change(source)
        git(source, "add", "-A")
        git(source, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", tag)
        git(source, "-c", "user.name=t", "-c", "user.email=t@t", "tag", "-a", tag, "-m", tag)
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

    subprocess.run(["git", "init", "-q", "--bare", str(tmp_path / "origin.git")], check=True)
    release("2026.01.01.1")
    clone = home / ".local/share/dotfiles-release"
    subprocess.run(["git", "clone", "-q", str(tmp_path / "origin.git"), str(clone)], check=True, env=env)
    git(clone, "checkout", "-q", "--detach", "2026.01.01.1")
    subprocess.run([str(clone / "bin/dotfiles"), "dev", "off"], check=True, env=env, capture_output=True)

    system_ = type("System", (), {})()
    system_.home, system_.clone, system_.release, system_.update = home, clone, release, update
    system_.calls = lambda: (home / "calls").read_text().splitlines()
    return system_


def described(clone):
    return subprocess.run(["git", "-C", str(clone), "describe", "--tags"], capture_output=True, text=True).stdout.strip()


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
