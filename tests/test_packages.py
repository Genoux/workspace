import os
import shutil
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]


def test_offhand_upgrade_rebuilds_once_and_leaves_github_checkout_clean(tmp_path):
    previous = "3d6b45fb29215574b4c7ea44fe973695aa11b01b"
    original = "pkgver=0.8.1\nsha256sums=('a9bc82316f1fae8893ae3de3c1adc79670f59536215b7ffc9a66d205000fcee2')\n"
    shutil.copytree(REPO / "lib", tmp_path / "lib")
    tools = tmp_path / "bin"
    tools.mkdir()
    shutil.copy(REPO / "bin/dotfiles-custom", tools)
    packages = tmp_path / "packages"
    packages.mkdir()
    (packages / "custom.package").write_text("Genoux/offhand\n")
    checkout = tmp_path / ".cache/dotfiles/custom/Genoux/offhand"
    (checkout / ".git").mkdir(parents=True)
    (checkout / "PKGBUILD").write_text(original)
    (checkout / "offhand.install").write_text("install script\n")
    record = tmp_path / ".local/state/dotfiles/custom-built"
    record.parent.mkdir(parents=True)
    record.write_text(f"Genoux/offhand {previous}\n")
    for name, body in {
        "gh": 'test "$1 $2" = "auth status"',
        "pacman": 'test "$1 $2" = "-Q offhand"',
        "git": '''case "$3" in
            pull) exit 0 ;;
            rev-parse) echo "$REVISION" ;;
            show) cat "$2/${4#HEAD:}" ;;
            *) exit 1 ;;
        esac''',
        "makepkg": 'test -s offhand.install && cat PKGBUILD >> "$HOME/builds"',
    }.items():
        path = tools / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def update(revision):
        env = {"HOME": str(tmp_path), "PATH": f"{tools}:/usr/bin", "REVISION": revision,
               "DOTFILES_SUDO_KEEPALIVE": "test"}
        subprocess.run([tools / "dotfiles-custom"], env=env, check=True)

    update(previous)
    update(previous)
    assert (checkout / "PKGBUILD").read_text() == original
    corrected = (tmp_path / "builds").read_text()
    assert corrected.count("pkgver=0.9.1") == 1
    assert "6c3d6de55c5c52c3fcbb9cd99f6a32a2568b596227c5ee7d0a853682e7e6c39f" in corrected
    assert record.read_text() == f"Genoux/offhand {previous} offhand-0.9.1\n"
    (checkout / "PKGBUILD").write_text("pkgver=0.9.2\n")
    update("new-revision")
    assert (tmp_path / "builds").read_text() == corrected + "pkgver=0.9.2\n"
    assert record.read_text() == "Genoux/offhand new-revision\n"


def pending_swaps(tmp_path, installed):
    stubs = tmp_path / "stubs"
    stubs.mkdir(exist_ok=True)
    pacman = stubs / "pacman"
    pacman.write_text("#!/bin/sh\n[ \"$1\" = -Q ] || exit 2\ncase \" $INSTALLED \" in *\" $2 \"*) exit 0;; esac\nexit 1\n")
    pacman.chmod(0o755)
    env = {**os.environ, "PATH": f"{stubs}:/usr/bin:/bin", "INSTALLED": " ".join(installed), "HOME": str(tmp_path)}
    script = f'source "{REPO}/lib/core.sh"; source "{REPO}/lib/packages.sh"; pending_swaps'
    result = subprocess.run(["bash", "-c", script], env=env, capture_output=True, text=True, check=True)
    return result.stdout.split()


def test_old_jack_with_steam_swaps_both_halves(tmp_path):
    assert pending_swaps(tmp_path, ["jack2", "lib32-jack2"]) == ["pipewire-jack", "lib32-pipewire-jack"]


def test_old_jack_without_steam_swaps_only_jack(tmp_path):
    assert pending_swaps(tmp_path, ["jack2"]) == ["pipewire-jack"]


def test_a_machine_already_on_pipewire_swaps_nothing(tmp_path):
    assert pending_swaps(tmp_path, ["pipewire-jack", "lib32-pipewire-jack"]) == []


def run_with_errexit(tmp_path, script):
    env = {**os.environ, "HOME": str(tmp_path)}
    full = f'set -euo pipefail; source "{REPO}/lib/core.sh"; source "{REPO}/lib/packages.sh"; {script}'
    return subprocess.run(["bash", "-c", full], env=env, capture_output=True, text=True)


def test_a_manifest_ending_in_a_comment_or_blank_line_still_succeeds(tmp_path):
    manifest = tmp_path / "list.package"
    manifest.write_text("one\n# a trailing comment\n\n")
    result = run_with_errexit(tmp_path, f'manifest_entries "{manifest}"; echo reached-the-end')
    assert result.returncode == 0, result.stderr
    assert result.stdout.split() == ["one", "reached-the-end"]


def test_every_package_list_reads_cleanly_under_errexit(tmp_path):
    result = run_with_errexit(tmp_path, "official_packages >/dev/null; aur_packages >/dev/null; managed_packages >/dev/null; echo ok")
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "ok"


def test_rebuild_tracks_package_and_library_versions(tmp_path):
    shutil.copytree(REPO / "lib", tmp_path / "lib")
    tools = tmp_path / "bin"
    tools.mkdir()
    shutil.copy(REPO / "bin/dotfiles-custom", tools)
    packages = tmp_path / "packages"
    packages.mkdir()
    (packages / "rebuild.package").write_text("quickshell qt6-base\n")
    state = tmp_path / ".local/state/dotfiles"
    state.mkdir(parents=True)
    record = state / "custom-built"
    record.write_text("rebuild/quickshell 0.3.2-1 6.12.1-2\n")
    for name, body in {
        "pacman": 'case "$1" in -Si) echo "Version : 0.3.2-1";; -Q) echo "$2 $QT";; esac',
        "git": 'echo "$*" >> "$HOME/clones"; exit 1',
    }.items():
        script = tools / name
        script.write_text("#!/bin/sh\n" + body + "\n")
        script.chmod(0o755)

    def run(qt):
        env = {"HOME": str(tmp_path), "PATH": f"{tools}:/usr/bin:/bin",
               "QT": qt, "DOTFILES_SUDO_KEEPALIVE": "test"}
        return subprocess.run([tools / "dotfiles-custom"], env=env, text=True, capture_output=True)

    assert run("6.12.1-2").returncode == 0
    assert not (tmp_path / "clones").exists()
    assert run("6.12.2-1").returncode != 0
    assert "--branch 0.3.2-1" in (tmp_path / "clones").read_text()
    assert record.read_text() == "rebuild/quickshell 0.3.2-1 6.12.1-2\n"
