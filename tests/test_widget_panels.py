import json
import os
from pathlib import Path
import re
import shutil
import socket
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


def test_notification_replacements_and_page_switch(tmp_path):
    output = run_panel(tmp_path, "notification_states.qml", private_bus=True)
    assert "Notification states passed" in output, output


def test_clipboard_and_capture_copy_failures_can_be_retried(tmp_path):
    tools = tmp_path / "bin"
    tools.mkdir()
    (tmp_path / "test image.png").write_bytes(b"pixels")
    for name, body in {
        "wl-copy": '''if [ ! -e "$HOME/tried" ]; then touch "$HOME/tried"; exit 1; fi
cat > "$HOME/copied"''',
        "notify-send": 'echo "$*" > "$HOME/notification"',
    }.items():
        command = tools / name
        command.write_text("#!/bin/sh\n" + body + "\n")
        command.chmod(0o755)
    output = run_panel(tmp_path, "capture_states.qml")
    assert "Capture states passed" in output, output
    assert (tmp_path / "copied").read_bytes() == b"pixels"
    assert "Could not copy capture" in (tmp_path / "notification").read_text()


@pytest.mark.parametrize("scale", ["1", "1.25", "2"])
def test_panel_geometry(tmp_path, scale):
    with socket.socket(socket.AF_UNIX) as agent:
        agent.bind(str(tmp_path / "machine-agent.sock"))
        agent.listen()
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


def test_update_states(tmp_path):
    command = tmp_path / ".local/share/dotfiles/bin/dotfiles"
    command.parent.mkdir(parents=True)
    command.write_text("""#!/bin/sh
if [ "$1" = status ]; then
    if [ -f "$HOME/retried" ]; then
        echo '{"version":"recovered"}'
        exit 0
    fi
    echo '{"version":"stale"}'
    exit 1
fi
if [ ! -f "$HOME/attempted" ]; then
    touch "$HOME/attempted"
    exit 1
fi
state="$HOME/.local/state/dotfiles"
touch "$HOME/retried"
echo '{"release_available":false,"packages_pending":0}' > "$state/check.new"
mv "$state/check.new" "$state/check.json"
""")
    command.chmod(0o755)
    state = tmp_path / ".local/state/dotfiles"
    state.mkdir(parents=True)
    (state / "check.json").write_text('{"release_available":false,"packages_pending":0}')
    output = run_panel(tmp_path, "update_states.qml")
    assert "Update states passed" in output, output


def test_graphical_update_lifecycle(tmp_path):
    tools = tmp_path / ".local/share/dotfiles/bin"
    tools.mkdir(parents=True)
    state = tmp_path / ".local/state/dotfiles"
    state.mkdir(parents=True)
    (state / "check.json").write_text(json.dumps({
        "current": "2026.01.01.1", "latest": "2026.01.02.1",
        "release_available": True, "packages_pending": 0,
        "release_notes": "2026.01.02.1\n- fix(audio): restore output",
    }))
    (tools / "dotfiles").write_text("""#!/bin/sh
case "$1" in
    check) echo "$*" >> "$HOME/checked" ;;
    status) echo '{"version":"2026.01.01.1"}' ;;
esac
""")
    (tools / "dotfiles").chmod(0o755)
    shutil.copy(SHELL.parent / "bin/system-update", tools)
    stub(tmp_path, "systemctl", """
case "$*" in
    "--user start dotfiles-update.service")
        echo started >> "$HOME/calls"
        ;;
    "--user show dotfiles-update.service"*)
        echo ActiveState=active
        echo 'StatusText=4/12 Packages'
        ;;
    *) exit 1 ;;
esac
""")
    output = run_panel(tmp_path, "update_lifecycle.qml")
    assert "Update lifecycle passed" in output, output
    assert (tmp_path / "calls").read_text() == "started\n"
    assert (tmp_path / "checked").read_text() == "check --first-online\n"


def stub(tmp_path, name, script):
    path = tmp_path / "bin" / name
    path.parent.mkdir(exist_ok=True)
    path.write_text("#!/bin/sh\nset -eu\n" + script)
    path.chmod(0o755)


def test_wifi_refresh_during_join_and_adapter_loss(tmp_path):
    stub(tmp_path, "ip", "exit 0")
    stub(tmp_path, "busctl", """
cd "$HOME"
case "$*" in
    *GetManagedObjects)
        if [ -f absent ]; then
            echo '{"data":[{}]}'
        elif [ -f drop ]; then
            touch absent
            exit 1
        else
            [ ! -f joining ] || touch polled
            echo '{"data":[{
                "/wifi":{"net.connman.iwd.Device":{"Name":{"data":"wlan0"},"Powered":{"data":true}},
                         "net.connman.iwd.Station":{"State":{"data":"disconnected"}}},
                "/open":{"net.connman.iwd.Network":{"Name":{"data":"Cafe"},"Type":{"data":"open"}}},
                "/locked":{"net.connman.iwd.Network":{"Name":{"data":"Home"},"Type":{"data":"psk"}}}
            }]}'
        fi ;;
    *GetOrderedNetworks) echo '{"data":[[["/open",-4500],["/locked",-6700]]]}' ;;
    *GetDiagnostics) echo '{"data":[{}]}' ;;
    *" Connect")
        touch joining
        for i in $(seq 1 100); do
            [ ! -f polled ] || break
            sleep 0.02
        done
        sleep 0.15
        exit 1 ;;
    *" Scan") exit 1 ;;
    set-property*) touch drop ;;
    *) exit 1 ;;
esac
""")
    output = run_panel(tmp_path, "wifi_states.qml")
    assert "Wi-Fi states passed" in output, output
    assert (tmp_path / "polled").exists()


def test_bluetooth_power_retry_and_scan_cleanup(tmp_path):
    def mock_adapter(config):
        service = config / "services/BluetoothState.qml"
        source = service.read_text().replace(
            "readonly property var adapter: Bluez.Bluetooth.defaultAdapter", "property var adapter: null"
        )
        service.write_text(source.replace("powerVerifyDelayMs: 1000", "powerVerifyDelayMs: 40"))

    stub(tmp_path, "bluetoothctl", """
case "$*" in
    *" connect "*) echo 'Failed to connect' >&2; exit 0 ;;
esac
echo "$*" >> "$HOME/attempts"
exit 1
""")
    output = run_panel(tmp_path, "bluetooth_states.qml", prepare=mock_adapter)
    assert "Bluetooth states passed" in output, output
    assert (tmp_path / "attempts").read_text().splitlines() == ["power on"] * 3


def test_settings_rejects_failed_and_incomplete_results(tmp_path):
    stub(tmp_path, "preview", """
cd "$HOME"
if [ ! -f failed ]; then
    touch failed
    echo '{"state":"ready","groups":[],"managed":0,"changed":0}'
    exit 1
elif [ ! -f incomplete ]; then
    touch incomplete
    echo '{"state":"ready"}'
else
    mv "$0" "$HOME/finished"
    echo '{"state":"ready","groups":[],"managed":0,"changed":0}'
fi
""")
    output = run_panel(tmp_path, "settings_states.qml")
    assert "Settings states passed" in output, output


@pytest.mark.parametrize("cached", [False, True])
def test_weather_recovers_without_overwriting_good_data(tmp_path, cached):
    def real_weather(config):
        shutil.copyfile(SHELL / "services/WeatherState.qml", config / "services/WeatherState.qml")

    cache = tmp_path / ".cache/quickshell-weather-local.json"
    cache.parent.mkdir()
    if cached:
        cache.write_text('Ottawa\n{"current_condition":[{"temp_C":"0","weatherCode":"116"}]}')
    stub(tmp_path, "ip", "exit 1")
    stub(tmp_path, "curl", """
cd "$HOME"
if [ ! -f attempted ]; then
    touch attempted
    sleep 0.2
    echo '{"current_condition":[{"temp_C":"99"}]}'
    exit 18
fi
echo '{"current_condition":[{"temp_C":"-4","weatherCode":"119"}],
       "weather":[{"date":"2026-12-17","mintempC":"-8","maxtempC":"2",
                   "hourly":[{"weatherCode":"113"},{"weatherCode":"230"}]}]}'
""")
    output = run_panel(tmp_path, "weather_states.qml", prepare=real_weather)
    assert f"Weather recovered from {('cache' if cached else 'empty')}" in output, output
    assert json.loads(cache.read_text().split("\n", 1)[1])["current_condition"][0]["temp_C"] == "-4"


def test_sound_tracks_available_devices_and_flushes_each_level(tmp_path):
    def mock_pipewire(config):
        source = (SHELL / "services/AudioState.qml").read_text()
        source = source.replace("readonly property var nodes: Pipewire.nodes", "property var nodes: []")
        source = source.replace("readonly property var sink: Pipewire.defaultAudioSink", "property var sink: null")
        source = source.replace("readonly property var source: Pipewire.defaultAudioSource", "property var source: null")
        source = source.replace("return Pipewire.nodes.values", "return root.nodes")
        source = source.replace("objects: root.trackedNodes", "objects: []")
        (config / "services/AudioState.qml").write_text(source)

    stub(tmp_path, "wpctl", 'echo "$*" >> "$HOME/levels"')
    output = run_panel(tmp_path, "sound_states.qml", prepare=mock_pipewire)
    assert "Sound states passed" in output, output
    assert sorted((tmp_path / "levels").read_text().splitlines()) == [
        "set-volume 11 0.7", "set-volume 12 0.4",
    ]


def test_media_ignores_unavailable_timeline_and_disappearing_player(tmp_path):
    def mock_player(config):
        service = config / "services/MediaPlayers.qml"
        source = service.read_text().replace(
            "readonly property var player: pickActivePlayer()", "property var player: null"
        )
        service.write_text(source)

    output = run_panel(tmp_path, "media_states.qml", prepare=mock_player)
    assert "Media states passed" in output, output


def test_battery_warnings_require_a_valid_discharging_battery(tmp_path):
    def mock_battery(config):
        service = config / "services/BatteryState.qml"
        source = service.read_text().replace(
            "readonly property var device: UPower.displayDevice", "property var device: null"
        )
        service.write_text(source)

    stub(tmp_path, "notify-send", 'echo "$4" >> "$HOME/warnings"')
    output = run_panel(tmp_path, "battery_states.qml", prepare=mock_battery)
    assert "Battery states passed" in output, output
    assert (tmp_path / "warnings").read_text().splitlines() == ["normal", "critical", "critical"]


def test_agent_offers_provider_sign_in_without_local_service(tmp_path):
    output = run_panel(tmp_path, "agent_states.qml")
    assert "Standalone providers available" in output, output


def test_agent_chat_without_service(tmp_path):
    helper = tmp_path / ".local/share/dotfiles/bin/system-ai"
    helper.parent.mkdir(parents=True)
    helper.write_text('#!/bin/bash\n[ "$*" = "codex chat" ] || exit 2\ncat >> "$HOME/prompts"\necho "test reply"\n')
    helper.chmod(0o755)
    output = run_panel(tmp_path, "agent_chat.qml")
    assert "Provider chat passed" in output, output
    prompts = (tmp_path / "prompts").read_text()
    assert "test reply" in prompts and "second question" in prompts
