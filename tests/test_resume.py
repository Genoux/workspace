import os
import shutil
import subprocess
from pathlib import Path

import pytest


@pytest.mark.parametrize(("status", "requests"), [
    ('[{"dpmsStatus":false}]', 2),
    ('[{"dpmsStatus":true},{"dpmsStatus":false}]', 1),
])
def test_resume_retries_wake_only_when_no_display_is_on(tmp_path, status, requests):
    script = Path(__file__).resolve().parents[1] / "bin/system-lock-after-sleep"
    shutil.copy(script, tmp_path)
    for name, body in {
        "sleep": "exit 0",
        "quickshell": 'echo "$HOME/.config/quickshell/lock.qml"',
        "system-lock": "exit 1",
        "system-bluetooth-reconnect": "exit 0",
        "hyprctl": """
case "$1" in
    monitors)
        if [ -f "$HOME/awake" ]; then
            echo '[{"dpmsStatus":true}]'
        else
            echo "$DISPLAYS"
        fi ;;
    dispatch)
        if [ -f "$HOME/wakes" ]; then touch "$HOME/awake"; fi
        echo "$2" >> "$HOME/wakes" ;;
esac
""",
    }.items():
        command = tmp_path / name
        command.write_text("#!/bin/sh\nset -eu\n" + body)
        command.chmod(0o755)
    subprocess.run(
        [tmp_path / script.name], check=True, timeout=4,
        env={"HOME": str(tmp_path), "PATH": f"{tmp_path}:{os.environ['PATH']}",
             "XDG_RUNTIME_DIR": str(tmp_path), "DISPLAYS": status},
    )
    assert (tmp_path / "wakes").read_text().splitlines() == ['hl.dsp.dpms("on")'] * requests
