import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

SHELL = Path(__file__).resolve().parents[1] / "quickshell"


def test_panel_windows_do_not_shadow_the_compositors_screen_property():
    for path in SHELL.rglob("*.qml"):
        source = path.read_text()
        if re.search(r"^PanelWindow\s*\{", source, re.MULTILINE):
            assert not re.search(r"^    (?:required )?property \w+ screen\b", source, re.MULTILINE), path


def run_panel(tmp_path, scenario, scale="1", platform="offscreen", prepare=None, private_bus=False):
    if not shutil.which("qs"):
        pytest.skip("Quickshell is not installed")

    tests = Path(__file__).resolve().parent
    config = tmp_path / "qs"
    shutil.copytree(SHELL, config)
    (config / "services/WeatherState.qml").write_text(
        'pragma Singleton\nimport Quickshell\nSingleton { property string icon: "unknown" }\n'
    )
    shutil.copyfile(tests / "AudioState.qml", config / "services/AudioState.qml")
    shutil.copyfile(tests / scenario, config / "shell.qml")
    if prepare:
        prepare(config)
    preview = tmp_path / "bin/preview"
    command = ["qs", "-p", str(config), "--no-color"]
    if private_bus:
        if not (shutil.which("dbus-run-session") and shutil.which("notify-send")):
            pytest.skip("Notification test needs dbus-run-session and notify-send")
        command = ["dbus-run-session", "--", *command]
    result = subprocess.run(
        command,
        env={
            "PATH": f"{tmp_path}/bin:{os.environ['PATH']}",
            "HOME": str(tmp_path),
            "XDG_RUNTIME_DIR": str(tmp_path),
            "QT_QPA_PLATFORM": platform,
            "QT_QUICK_BACKEND": "software",
            "QT_SCALE_FACTOR": scale,
            "QS_CHEZMOI_PREVIEW_HELPER": str(preview) if preview.exists() else "/usr/bin/true",
        },
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=10,
        text=True,
    )
    assert result.returncode == 0, result.stdout
    for error in ("Binding loop", "ReferenceError:", "TypeError:", "Cannot assign"):
        assert error not in result.stdout, result.stdout
    return result.stdout


@pytest.mark.parametrize("scale", ["1", "1.25", "2"])
def test_panel_geometry(tmp_path, scale):
    output = run_panel(tmp_path, "panel_geometry.qml", scale)
    assert "Panel geometry passed" in output, output


def test_rail_shortcuts_follow_the_target_screen(tmp_path):
    screens = tmp_path / "screens.json"
    screens.write_text(json.dumps({"screens": [
        {"name": "laptop", "width": 1920, "height": 1080, "logicalDpi": 96, "logicalBaseDpi": 96},
        {"name": "external", "x": 1920, "width": 3840, "height": 2160, "logicalDpi": 192, "logicalBaseDpi": 96},
    ]}))
    output = run_panel(tmp_path, "rail_shortcuts.qml", platform=f"offscreen:configfile={screens}")
    assert "Rail shortcuts passed" in output, output
