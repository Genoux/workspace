import os
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "bin/system-bluetooth-reconnect"
HEADSET = "00:00:00:00:00:01"
SPEAKER = "00:00:00:00:00:02"
KEYBOARD = "00:00:00:00:00:03"


@pytest.fixture
def bluetooth(tmp_path):
    for name, body in {
        "sleep": "exit 0",
        "bluetoothctl": """
cd "$HOME"
case "$1" in
    power) ;;
    show) echo "Powered: yes" ;;
    devices)
        if [ -e stalled ]; then exec /usr/bin/sleep 3; fi
        for device in 00:*; do echo "Device $device"; done ;;
    info) cat "$2" ;;
    connect)
        echo "$2" >> attempts
        if [ -f "offline-$2" ]; then
            echo "Failed to connect" >&2
            exit 0
        fi
        sed -i 's/Connected: no/Connected: yes/' "$2"
        if [ -f "timeout-$2" ]; then exit 124; fi ;;
    *) exit 1 ;;
esac
""",
    }.items():
        command = tmp_path / name
        command.write_text("#!/bin/sh\nset -eu\n" + body)
        command.chmod(0o755)

    def run(action="reconnect"):
        attempts = tmp_path / "attempts"
        attempts.write_text("")
        subprocess.run(
            [SCRIPT, action], check=True, timeout=5,
            env={"PATH": f"{tmp_path}:{os.environ['PATH']}", "HOME": str(tmp_path)},
        )
        return attempts.read_text().splitlines()

    return run


def device(home, mac, connected="no", trusted="yes", blocked="no"):
    icon = "input-keyboard" if mac == KEYBOARD else "audio-headset"
    (home / mac).write_text(
        f"Icon: {icon}\nPaired: yes\nTrusted: {trusted}\nBlocked: {blocked}\nConnected: {connected}\n"
    )


def test_unavailable_saved_speaker_falls_back_after_retries(tmp_path, bluetooth):
    device(tmp_path, SPEAKER, connected="yes")
    device(tmp_path, HEADSET)
    device(tmp_path, KEYBOARD, connected="yes")
    bluetooth("save")
    assert (tmp_path / ".local/state/dotfiles/bluetooth-last-audio").read_text() == SPEAKER + "\n"
    device(tmp_path, SPEAKER)
    device(tmp_path, KEYBOARD)
    (tmp_path / f"offline-{SPEAKER}").touch()
    assert bluetooth() == [KEYBOARD, SPEAKER, SPEAKER, SPEAKER, HEADSET]
    assert bluetooth() == []


def test_connect_timeout_after_success_does_not_start_another_sink(tmp_path, bluetooth):
    device(tmp_path, HEADSET)
    device(tmp_path, SPEAKER)
    (tmp_path / f"timeout-{HEADSET}").touch()
    assert bluetooth() == [HEADSET]


def test_resume_skips_untrusted_and_blocked_devices(tmp_path, bluetooth):
    device(tmp_path, HEADSET, trusted="no")
    device(tmp_path, SPEAKER, blocked="yes")
    device(tmp_path, KEYBOARD, blocked="yes")
    assert bluetooth() == []


def test_stalled_adapter_preserves_saved_speaker_before_sleep(tmp_path, bluetooth):
    device(tmp_path, SPEAKER, connected="yes")
    bluetooth("save")
    (tmp_path / "stalled").touch()
    bluetooth("save")
    assert (tmp_path / ".local/state/dotfiles/bluetooth-last-audio").read_text() == SPEAKER + "\n"
