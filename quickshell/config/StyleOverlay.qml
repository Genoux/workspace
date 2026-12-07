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
    // Rules and edges *inside* a surface — separators, input outlines, the
    // selected-row border.
    readonly property color borderSubtle: StyleTokens.alphaHairline
    // Kept under the compositor's blur threshold. Hyprland blurs per pixel,
    // all or nothing, wherever alpha exceeds ignore_alpha. The threshold
    // sits just under the surface's own alpha, so a rounded corner's thin,
    // antialiased edge shows the real background like the pixels beside it,
    // rather than a sliver of blurred backdrop standing out as a bright rim; and
    // a shadow below it is never blurred into a halo.
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.2)
    readonly property int shadowOffset: 4
    readonly property int shadowBlur: 12
    // Odd and at least blur * 2 + 1, or DropShadow bands visibly.
    readonly property int shadowSamples: shadowBlur * 2 + 1
    readonly property real hiddenScale: 0.98
    // The island's own opening: its easing and timing, so a panel that takes
    // over from the island moves the way the island does.
    readonly property int showDuration: StyleIsland.expandInDuration
    readonly property int hideDuration: StyleTokens.motionExitDuration
}
