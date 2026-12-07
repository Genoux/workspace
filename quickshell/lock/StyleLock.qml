import QtQuick
import Quickshell
import qs
import qs.config
pragma Singleton

Singleton {
    // ── Wallpaper / dim ───────────────────────────────────────────────────────
    readonly property real wallpaperBlur: 0.8
    readonly property int wallpaperBlurMax: 48
    readonly property real wallpaperDimOpacity: 0.2
    // Blurred anyway, so decoded small: quick to prepare, cheap to keep warm.
    readonly property int wallpaperDecodeWidth: 1280
    // ── Clock ─────────────────────────────────────────────────────────────────
    readonly property string fontDisplay: "SF Pro Display"
    readonly property int clockFontSize: 160
    readonly property string clockStyleName: "Bold"
    readonly property real clockLetterSpacing: -4 // px; tightens the display digits
    readonly property color clockColor: Qt.rgba(1, 1, 1, 0.92)
    // ── Date ──────────────────────────────────────────────────────────────────
    readonly property int dateFontSize: 18
    readonly property string dateStyleName: "Semibold"
    readonly property real dateLetterSpacing: 3 // px
    readonly property color dateColor: Qt.rgba(1, 1, 1, 0.7)
    readonly property int dateClockSpacing: -16 // px; the clock's line box carries its own air
    // ── Island ────────────────────────────────────────────────────────────────
    readonly property color islandContentColor: Colors.base05
    // ── Failure ───────────────────────────────────────────────────────────────
    readonly property color failureColor: Qt.rgba(1, 0.18, 0.18, 0.9)
    readonly property int failureShakeDistance: 8
    readonly property int failureShakeStep: 45
    readonly property int failureHoldDuration: 3000
    // ── Animation ─────────────────────────────────────────────────────────────
    // The backdrop grows out of the island as it closes and shrinks back into
    // it as it springs open. Reaching the far corners takes longer than the
    // island's own motion, so it eases out to settle fast and read as one.
    readonly property int revealInDuration: 380
    readonly property int revealInEasing: Easing.OutCubic
    readonly property int revealOutDuration: 320
    readonly property int revealOutEasing: Easing.InOutCubic
    // The compositor lock is held until the backdrop is back in the island.
    readonly property int unlockDuration: revealOutDuration
}
