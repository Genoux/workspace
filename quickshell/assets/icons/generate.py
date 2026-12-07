# /// script
# requires-python = ">=3.12"
# dependencies = ["fonttools"]
# ///
"""Write the shell's symbolic icons from the installed Material Symbols Rounded.

Filled, like Pond's glyphs. Run with `uv run quickshell/assets/icons/generate.py`.
The font comes from the ttf-material-symbols-variable package (Apache-2.0).
"""

from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

FONT = Path("/usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf")
# opsz 20 is the font's cut for small UI sizes. Grade -25 is Google's advice for
# light glyphs on a dark ground: at 0 they bloom and read heavier than drawn.
AXES = {"FILL": 1, "GRAD": -25, "opsz": 20, "wght": 400}
GRID = 960

ICONS = {
    "user-home": "home",
    "system-search": "search",
    "audio-x-generic": "music_note",
    "audio-volume-high": "volume_up",
    "audio-volume-medium": "volume_down",
    "audio-volume-low": "volume_mute",
    "audio-volume-muted": "volume_off",
    "network-wireless-signal-excellent": "wifi",
    "network-wireless-offline": "wifi_off",
    "network-wired": "lan",
    "bluetooth-active": "bluetooth",
    "bluetooth": "bluetooth",
    "gnome-photos": "photo_camera",
    "camera-video": "videocam",
    "notification": "notifications",
    "notifications-disabled": "notifications_off",
    "view-more": "more_horiz",
    "media-skip-backward": "skip_previous",
    "media-skip-forward": "skip_next",
    "media-playback-start": "play_arrow",
    "media-playback-pause": "pause",
    "media-playback-stop": "stop",
    "media-record": "radio_button_checked",
    "weather-clear": "clear_day",
    "weather-clear-night": "dark_mode",
    "weather-few-clouds": "partly_cloudy_day",
    "weather-few-clouds-night": "partly_cloudy_night",
    "weather-overcast": "cloud",
    "weather-showers": "rainy",
    "weather-showers-scattered": "rainy_light",
    "weather-snow": "weather_snowy",
    "weather-storm": "thunderstorm",
    "weather-fog": "foggy",
    "weather-windy": "air",
    "preferences-desktop-wallpaper": "wallpaper",
    "system-lock-screen": "lock",
    "object-select": "check",
    "emblem-ok": "check",
    "go-next": "chevron_right",
    "go-previous": "chevron_left",
    "audio-input-microphone": "mic",
    "audio-input-microphone-muted": "mic_off",
    "window": "web_asset",
    "video-display": "desktop_windows",
    "crop": "crop_free",
    "tools-timer": "timer",
    "window-close": "close",
    "system-shutdown": "power_settings_new",
    "system-reboot": "restart_alt",
    "system-suspend": "bedtime",
    "system-log-out": "logout",
    "dialog-information": "info",
    "utilities-terminal": "terminal",
    "view-list": "list",
    "view-grid": "grid_view",
    "calendar": "calendar_today",
    "edit-paste": "content_paste",
    "utilities-system-monitor": "monitoring",
    "emblem-favorite": "favorite",
    "view-restore": "filter_none",
}


def path_data(glyphs, name: str) -> str:
    # The filled form is its own glyph, swapped in by a substitution rather
    # than reached along the FILL axis; glyphs with no fill form are solid already.
    name = f"{name}.fill" if f"{name}.fill" in glyphs else name
    pen = SVGPathPen(glyphs)
    # Font units grow upward from the baseline; SVG grows downward.
    glyphs[name].draw(TransformPen(pen, (1, 0, 0, -1, 0, GRID)))
    return pen.getCommands()


def main() -> None:
    glyphs = instancer.instantiateVariableFont(TTFont(FONT), AXES).getGlyphSet()
    target = Path(__file__).parent
    for icon, glyph in ICONS.items():
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {GRID} {GRID}">'
            f'<path fill="#ffffff" d="{path_data(glyphs, glyph)}"/></svg>\n'
        )
        (target / f"{icon}-symbolic.svg").write_text(svg)
    print(f"{len(ICONS)} icons in {target}")


if __name__ == "__main__":
    main()
