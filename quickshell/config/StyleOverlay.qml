pragma Singleton

import Quickshell

import QtQuick
import qs

Singleton {
    readonly property color backdrop: "#191818"
    readonly property real backdropOpacity: 0
    // Two materials, after Pond's (Daylight.qml). The dense panel is for
    // surfaces blurring the windows behind them, where only a dense fill keeps
    // a white window from glowing through. The card is for the closed island
    // over its xray blur; open, it deepens to cardOpen so the windows behind
    // read as colour, not texture.
    readonly property color surface: Qt.alpha("#202020", 0.8)
    readonly property color card: Qt.rgba(0, 0, 0, 0.3)
    readonly property color cardOpen: Qt.alpha("#121212", 0.7)
    // A light rim, even all round: Pond's card outline colour (Daylight.qml,
    // sidebarCardOutline), fainter than its 0.1, which read as a frame here.
    readonly property color edge: Qt.alpha("#F9EFFF", 0.06)
    // Where a fading rim (the launcher's) is gone, as a fraction of the
    // surface's height from its top.
    readonly property real rimFadeEnd: 0.85
    // Rules and edges *inside* a surface — separators, input outlines, the
    // selected-row border.
    readonly property color borderSubtle: StyleTokens.alphaHairline
    // COSMIC's dialog shadow (libcosmic Container::Dialog, `shade` in dark
    // mode). Safe this dense only because the glass asks for its own blur
    // region (GlassSurface): no layer rule blurs the shadow into a halo.
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.32)
    readonly property int shadowOffset: 4
    readonly property int shadowBlur: 16
    // Odd and at least blur * 2 + 1, or DropShadow bands visibly.
    readonly property int shadowSamples: shadowBlur * 2 + 1
    readonly property real hiddenScale: 0.98
    // The island's own opening: its easing and timing, so a panel that takes
    // over from the island moves the way the island does.
    readonly property int showDuration: StyleIsland.expandInDuration
    readonly property int hideDuration: StyleTokens.motionExitDuration
}
