pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The Material You palette, mapped onto base16 slots so the shells stay
// visually identical. matugen writes it as data on every wallpaper change
// (matugen/templates/quickshell-colors.json), and this file reads it live.
// Generating this file as QML instead made every wallpaper swap hot-reload the
// whole shell, closing whatever was open.
Singleton {
    // Background / surface ramp (darkest -> lightest)
    property color base00: palette.base00 // Background: surface_dim
    property color base01: palette.base01 // Surface: surface
    property color base02: palette.base02 // Selection: surface_container_high
    property color base03: palette.base03 // Lines / comments: surface_container_highest
    property color base04: palette.base04 // Muted text: on_surface_variant
    property color base05: palette.base05 // Text: on_surface
    property color base06: palette.base06 // Light text: on_surface
    property color base07: palette.base07 // Primary text: on_background

    // Accent colors (Material You roles mapped to base16 hue slots)
    property color base08: palette.base08 // Red: error
    property color base09: palette.base09 // Orange: secondary
    property color base0A: palette.base0A // Yellow: tertiary
    property color base0B: palette.base0B // Green: primary
    property color base0C: palette.base0C // Cyan: tertiary_container
    property color base0D: palette.base0D // Blue: primary
    property color base0E: palette.base0E // Purple: secondary_container
    property color base0F: palette.base0F // Mauve: tertiary

    // bin/system-wallpaper renders the palette while the shell decodes the
    // wallpaper it was made from, so the two fade in together. The colours
    // settle in half the image's time: easing as slowly made the shell look a
    // step behind it. A switch landing mid-fade is not followed: WallpaperLayers
    // hurries the image, then decodes the next, while the palette eases at once
    // and arrives with the image about a quarter in. Following it would hold
    // the palette until the desktop's newest image starts fading.
    PaletteFade on base00 {}
    PaletteFade on base01 {}
    PaletteFade on base02 {}
    PaletteFade on base03 {}
    PaletteFade on base04 {}
    PaletteFade on base05 {}
    PaletteFade on base06 {}
    PaletteFade on base07 {}
    PaletteFade on base08 {}
    PaletteFade on base09 {}
    PaletteFade on base0A {}
    PaletteFade on base0B {}
    PaletteFade on base0C {}
    PaletteFade on base0D {}
    PaletteFade on base0E {}
    PaletteFade on base0F {}

    readonly property int wallpaperFadeDuration: 600
    readonly property int wallpaperHurryDuration: 150
    readonly property int paletteFadeDuration: wallpaperFadeDuration / 2
    // Set a turn after each file's first load, once its adapter holds the
    // values: changes before then snap instead of easing from the fallback.
    property bool paletteLoaded: false
    property bool toneLoaded: false

    // 1 when the wallpaper reads dark, 0 when light, from its mean luminance
    // (written beside the palette by bin/system-wallpaper). Wells lay light on
    // a dark one and dark on a light one; either kind alone vanished or turned
    // muddy. Eased, so they cross-fade as the wallpaper does.
    property real wallpaperDarkness: tone.luminance < 0.4 ? 1 : 0

    Behavior on wallpaperDarkness {
        enabled: Colors.toneLoaded

        NumberAnimation {
            duration: Colors.paletteFadeDuration
            easing.type: Easing.InOutQuad
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/dotfiles/theme/wallpaper-tone.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: Qt.callLater(() => Colors.toneLoaded = true)
        onLoadFailed: Qt.callLater(() => Colors.toneLoaded = true)

        JsonAdapter {
            id: tone

            property real luminance: 0
        }
    }

    // Read before the first frame and snapped in, so nothing paints in the
    // fallback first.
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/dotfiles/theme/quickshell-colors.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: Qt.callLater(() => Colors.paletteLoaded = true)
        onLoadFailed: Qt.callLater(() => Colors.paletteLoaded = true)

        // The fallback is a dark teal palette, shown only until matugen has
        // run once on a fresh machine.
        JsonAdapter {
            id: palette

            property string base00: "#0e1514"
            property string base01: "#0e1514"
            property string base02: "#252b2b"
            property string base03: "#2f3636"
            property string base04: "#bec9c7"
            property string base05: "#dde4e3"
            property string base06: "#dde4e3"
            property string base07: "#dde4e3"
            property string base08: "#ffb4ab"
            property string base09: "#b0ccca"
            property string base0A: "#b2c8e8"
            property string base0B: "#80d5d2"
            property string base0C: "#324863"
            property string base0D: "#80d5d2"
            property string base0E: "#324b4a"
            property string base0F: "#b2c8e8"
        }
    }
}
