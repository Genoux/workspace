import os
from pathlib import Path
import shutil
import subprocess

import pytest


def test_panel_geometry(tmp_path):
    if not shutil.which("qs"):
        pytest.skip("Quickshell is not installed")

    root = Path(__file__).resolve().parents[1]
    config = tmp_path / "qs"
    shutil.copytree(root / "quickshell", config)
    (config / "services/WeatherState.qml").write_text(
        'pragma Singleton\nimport Quickshell\nSingleton { property string icon: "unknown" }\n'
    )
    shutil.copyfile(root / "tests/AudioState.qml", config / "services/AudioState.qml")
    shutil.copyfile(root / "tests/panel_geometry.qml", config / "shell.qml")
    result = subprocess.run(
        ["qs", "-p", str(config), "--no-color"],
        env={
            "PATH": os.environ["PATH"],
            "HOME": str(tmp_path),
            "XDG_RUNTIME_DIR": str(tmp_path),
            "QT_QPA_PLATFORM": "offscreen",
            "QT_QUICK_BACKEND": "software",
            "QS_CHEZMOI_PREVIEW_HELPER": "/usr/bin/true",
        },
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=10,
        text=True,
    )
    assert result.returncode == 0 and "Panel geometry passed" in result.stdout, result.stdout
    for error in ("Binding loop", "ReferenceError:", "TypeError:", "Cannot assign"):
        assert error not in result.stdout, result.stdout
