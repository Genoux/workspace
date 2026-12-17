import fcntl
import json
import os
from pathlib import Path
import subprocess
import time

import pytest

BIN = Path(__file__).resolve().parents[1] / "bin"


def stub_commands(tools, commands):
    for name, body in commands.items():
        path = tools / name
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)


@pytest.fixture
def desktop(tmp_path):
    tools = tmp_path / "bin"
    tools.mkdir()
    stub_commands(tools, {
        "hyprctl": 'if [[ $1 == clients ]]; then echo "$CLIENTS"; else echo "$OUTPUTS"; fi',
        "slurp": "cat",
        "quickshell": 'echo "$*" >> "$HOME/ipc"; if [[ $4 == delay ]]; then echo 2; fi',
        "grim": '''echo "$*" >> "$HOME/grim"
printf "pixels" > "${!#}"
exit "${GRIM_STATUS:-0}"''',
        "wl-copy": 'cat > "$HOME/clipboard"',
        "wl-paste": 'if [[ $1 == --list-types ]]; then echo "$MIME"; else printf %s "$DATA"; fi',
        "notify-send": 'echo "$*" >> "$HOME/notifications"',
        "date": "echo 2026-12-17_10-08-11",
        "sleep": "exit 0",
    })
    return {
        "PATH": f"{tools}:/usr/bin",
        "HOME": str(tmp_path),
        "OUTPUTS": json.dumps([{"focused": True, "name": "DP-2", "scale": 2, "transform": 1,
                                "width": 3840, "height": 2160, "x": -1080, "y": 0, "activeWorkspace": {"id": 1}}]),
        "CLIENTS": json.dumps([{"mapped": True, "hidden": False, "workspace": {"id": 1},
                                "at": [-100, 1800], "size": [500, 500]}]),
    }


def test_output_captures_are_distinct_and_follow_the_focused_display(tmp_path, desktop):
    for _ in range(2):
        subprocess.run([BIN / "system-screenshot", "output", "--widget-delay"], env=desktop, check=True)
    shots = list((tmp_path / "Pictures").glob("*.png"))
    assert len(shots) == 2
    assert (tmp_path / "clipboard").read_bytes() == b"pixels"
    assert all(args.startswith("-o DP-2 ") for args in (tmp_path / "grim").read_text().splitlines())
    events = (tmp_path / "ipc").read_text().splitlines()
    assert events[1:4] == [f"ipc call capture countdown {n}" for n in [2, 1, 0]]
    for shot in shots:
        assert f"ipc call capture saved {shot}" in events


def test_window_capture_clips_at_scaled_rotated_output_edges(tmp_path, desktop):
    subprocess.run([BIN / "system-screenshot", "window"], env=desktop, check=True)
    assert (tmp_path / "grim").read_text().startswith("-g -100,1800 100x120 ")


def test_failed_capture_removes_the_partial_file_and_never_reports_success(tmp_path, desktop):
    result = subprocess.run([BIN / "system-screenshot", "output"], env={**desktop, "GRIM_STATUS": "1"})
    assert result.returncode != 0
    assert not list((tmp_path / "Pictures").iterdir())
    assert not (tmp_path / "clipboard").exists()
    assert not (tmp_path / "ipc").exists()
    assert "Screenshot failed" in (tmp_path / "notifications").read_text()


@pytest.mark.parametrize("encoder,recorder", [
    ("software", "wf-recorder"),
    ("nvenc", "wf-recorder"),
    ("vaapi", "wl-screenrec"),
])
@pytest.mark.parametrize("audio", [False, True])
def test_recording_keeps_still_frames(tmp_path, desktop, encoder, recorder, audio):
    (tmp_path / "Videos").mkdir()
    record = r'printf "%s\n" "$@" > "$HOME/${0##*/}"; exec /usr/bin/sleep 0.2'
    stub_commands(tmp_path / "bin", {
        "lsmod": "echo nvidia" if encoder == "nvenc" else "exit 0",
        "vainfo": "exit 0" if encoder == "vaapi" else "exit 1",
        "pgrep": "exit 1",
        "pkill": "exit 1",
        "pactl": 'if [[ $1 == load-module ]]; then echo 1; fi',
        "pw-link": 'echo screenrecord-mix:playback_FL',
        "wf-recorder": record,
        "wl-screenrec": record,
    })

    script = (BIN / "system-screenrecord").read_text().replace("/tmp/", "$HOME/")
    args = ["fullscreen", "audio"] if audio else ["fullscreen"]
    subprocess.run(["bash", "-c", script + "\nwait", "system-screenrecord", *args], env=desktop, check=True)
    flags = (tmp_path / recorder).read_text().splitlines()
    assert "--no-damage" in flags
    assert ("h264_nvenc" in flags) == (encoder == "nvenc")
    assert any(flag.split("=")[0] == "--audio" for flag in flags) == audio


def test_clipboard_does_not_publish_an_image_until_it_holds_the_history_lock(tmp_path, desktop):
    directory = tmp_path / ".local/state/dotfiles/clipboard"
    directory.mkdir(parents=True)
    flock = tmp_path / "bin/flock"
    flock.write_text('#!/bin/bash\ntouch "$HOME/waiting"\nexec /usr/bin/flock "$@"\n')
    flock.chmod(0o755)
    with (directory / ".lock").open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        capture = subprocess.Popen([BIN / "system-clipboard", "record"], stdin=subprocess.DEVNULL,
                                   env={**desktop, "MIME": "image/png", "DATA": "image data"})
        try:
            for _ in range(200):
                if (tmp_path / "waiting").exists():
                    break
                time.sleep(0.01)
            assert (tmp_path / "waiting").exists()
            assert not list((directory / "images").glob("*.png"))
        finally:
            fcntl.flock(lock, fcntl.LOCK_UN)
            assert capture.wait(timeout=5) == 0
    entry, = json.loads((directory / "history.json").read_text())["entries"]
    assert Path(entry["filePath"]).read_text() == "image data"
    assert entry["value"] == ""
