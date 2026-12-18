from pathlib import Path
import subprocess

import pytest

UI = Path(__file__).resolve().parents[1] / "installer/ui.sh"


def run_screen(tmp_path, commands):
    harness = f"""
    source "{UI}" --preview
    fit_panel() {{ :; }}
    draw() {{ printf '%s\\n' "$title" "$explanation" "${{body[@]}}" >>display; }}
    read_key() {{ key=enter; }}
    ask() {{ echo "Unexpected prompt: $1" >&2; exit 1; }}
    """
    result = subprocess.run(["bash", "-c", harness + commands], cwd=tmp_path, text=True,
                            capture_output=True, timeout=5)
    assert result.returncode == 0, result.stderr
    return (tmp_path / "display").read_text()


@pytest.mark.parametrize("scan", [":", "return 1", "printf '\\n\\tpsk\\n'"])
def test_wifi_with_no_networks_only_offers_offline_install(tmp_path, scan):
    display = run_screen(tmp_path, f"""
        wifi_networks() {{ {scan}; }}
        answers[WIFI]=old
        screen_wifi
        [[ ! -v 'answers[WIFI]' ]]
    """)
    assert "Skip, install offline" in display
    assert "secured" not in display


@pytest.mark.parametrize("network", ["Office:Guest", "skip", "Café Central"])
def test_network_names_round_trip_through_the_picker(tmp_path, network):
    display = run_screen(tmp_path, f"""
        wifi_networks() {{ printf '%s\\topen\\n' '{network}'; }}
        screen_wifi
        [[ ${{answers[WIFI]}} == '{network}' ]]
    """)
    assert network in display


def test_no_install_disk_explains_how_to_rescan_or_go_back(tmp_path):
    display = run_screen(tmp_path, """
        install_disks() { :; }
        read_key() { key=escape; }
        if screen_disk; then exit 1; fi
        [[ ! -v 'answers[DISK]' ]]
    """)
    assert "16 GiB" in display
    assert "No installation disk" in display


def test_rescan_prompts_for_the_selected_disk_before_accepting_it(tmp_path):
    display = run_screen(tmp_path, """
        install_disks() {
            if [[ -f attached ]]; then
                printf '/dev/vda\\tModel: sample\\t48 GB\\n'
            fi
        }
        read_key() { touch attached; key=enter; }
        ask() {
            [[ ! -v 'answers[DISK]' && $1 == 'Type ERASE to continue' ]] || return 1
            echo ERASE
        }
        screen_disk
        [[ ${answers[DISK]} == /dev/vda ]]
    """)
    assert "No installation disk" in display
    assert "Model: sample" in display


@pytest.mark.parametrize("choice,expected", [("install", "off"), ("ssh", "keys")])
def test_ssh_requires_a_deliberate_install_choice(tmp_path, choice, expected):
    run_screen(tmp_path, f"""
        answers=([LOCALE]=en_US.UTF-8 [KEYMAP]=us [DISK]=/dev/vda [ENCRYPT]=yes
            [USERNAME]=tester [PASSWORD]=test [HOSTNAME]=test [TIMEZONE]=UTC [FULLNAME]=Tester)
        disk_field() {{ echo "test disk"; }}
        machine_role() {{ echo laptop; }}
        choose() {{ cat >display; echo {choice}; }}
        screen_summary
        answers_file >result
        grep -qx 'SSH={expected}' result
    """)
