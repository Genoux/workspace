"""Write the shell's symbolic icons from Microsoft's Fluent UI System Icons (MIT).

Every Fluent icon is drawn as a pair, Regular and Filled, on the same grid, so
the shell can use both without the two reading as different sets: Regular goes
to assets/icons, Filled to assets/icons/filled. Run with
`python3 quickshell/assets/icons/generate.py`; it downloads from the pinned
commit, so a rerun writes the same files.
"""

import urllib.parse
import urllib.request
from pathlib import Path

COMMIT = "01621fd8adfdf16355d997c5bb144d00a9fc6ce8"
SOURCE = f"https://raw.githubusercontent.com/microsoft/fluentui-system-icons/{COMMIT}/assets"
# The 20px cut is drawn for the sizes the shell renders at (16 to 24).
SIZE = 20
# An outlined triangle or dot reads as hollow, not as a control, so transport
# and the record mark take their filled form in both folders. So does the X:
# Regular's hairline cross read as too big and too faint for a close control.
ALWAYS_FILLED = {"play", "pause", "stop", "previous", "next", "record", "dismiss"}

# freedesktop name the shell asks for -> Fluent folder
ICONS = {
    "user-home": "Home",
    "system-search": "Search",
    "audio-x-generic": "Music Note 2",
    "audio-volume-high": "Speaker 2",
    "audio-volume-medium": "Speaker 1",
    "audio-volume-low": "Speaker 0",
    "audio-volume-muted": "Speaker Mute",
    "network-wireless-signal-excellent": "WiFi 1",
    "network-wireless-offline": "WiFi Off",
    "network-wired": "Plug Connected",
    "bluetooth-active": "Bluetooth",
    "bluetooth": "Bluetooth",
    "gnome-photos": "Camera",
    "camera-video": "Video",
    "notification": "Alert",
    "notifications-disabled": "Alert Off",
    "view-more": "More Horizontal",
    "media-skip-backward": "Previous",
    "media-skip-forward": "Next",
    "media-playback-start": "Play",
    "media-playback-pause": "Pause",
    "media-playback-stop": "Stop",
    "media-record": "Record",
    "weather-clear": "Weather Sunny",
    "weather-clear-night": "Weather Moon",
    "weather-few-clouds": "Weather Partly Cloudy Day",
    "weather-few-clouds-night": "Weather Partly Cloudy Night",
    "weather-overcast": "Weather Cloudy",
    "weather-showers": "Weather Rain",
    "weather-showers-scattered": "Weather Drizzle",
    "weather-snow": "Weather Snow",
    "weather-storm": "Weather Thunderstorm",
    "weather-fog": "Weather Fog",
    "weather-windy": "Weather Squalls",
    "preferences-desktop-wallpaper": "Image",
    "system-lock-screen": "Lock Closed",
    "object-select": "Checkmark",
    "emblem-ok": "Checkmark",
    "go-next": "Chevron Right",
    "go-previous": "Chevron Left",
    "audio-input-microphone": "Mic",
    "audio-input-microphone-muted": "Mic Off",
    "window": "Window",
    "video-display": "Desktop",
    "crop": "Crop",
    "tools-timer": "Timer",
    "window-close": "Dismiss",
    "system-shutdown": "Power",
    "system-reboot": "Arrow Clockwise",
    "system-suspend": "Sleep",
    "system-log-out": "Sign Out",
    "dialog-information": "Info",
    "utilities-terminal": "Window Console",
    "view-list": "List",
    "view-grid": "Grid",
    "calendar": "Calendar",
    "edit-paste": "Clipboard",
    "utilities-system-monitor": "Pulse",
    "emblem-favorite": "Heart",
    "view-restore": "Square Multiple",
    "battery-caution": "Battery Warning",
    "edit-copy": "Copy",
    "edit-select-invert": "Edit",
    "find-location": "Location",
    "folder": "Folder",
    "temperature": "Temperature",
    "user-trash": "Delete",
    "view-reveal": "Eye",
    "audio-headphones": "Headphones",
    "audio-speakers": "Speaker 2",
    "sidebar-show": "Panel Left",
}


def fetch(folder: str, style: str) -> str:
    name = folder.lower().replace(" ", "_")
    style = "filled" if name in ALWAYS_FILLED else style
    url = f"{SOURCE}/{urllib.parse.quote(folder)}/SVG/ic_fluent_{name}_{SIZE}_{style}.svg"
    with urllib.request.urlopen(url) as response:
        return response.read().decode()


def main() -> None:
    target = Path(__file__).parent
    filled = target / "filled"
    filled.mkdir(exist_ok=True)
    for icon, folder in ICONS.items():
        (target / f"{icon}-symbolic.svg").write_text(fetch(folder, "regular"))
        (filled / f"{icon}-symbolic.svg").write_text(fetch(folder, "filled"))
    print(f"{len(ICONS)} icon pairs in {target}")


if __name__ == "__main__":
    main()
