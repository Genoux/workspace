import os
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]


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
