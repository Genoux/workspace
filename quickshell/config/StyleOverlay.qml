pragma Singleton

import Quickshell

import QtQuick
import qs

Singleton {
    readonly property color backdrop: "#191818"
    readonly property real backdropOpacity: 0
    // The glass, in one place: three materials, all the palette's own
    // background (wallpaper-derived, Colors.qml) at one opacity each. A new
    // wallpaper retints every surface; one number here moves every surface of
    // that kind.
    readonly property color glassTint: Colors.base00
    // Anything floating over windows: panels, the launcher, the OSD, the open
    // island, the lock card. Its blur sees the windows, so it needs
    // enough body that a white one cannot wash its text out.
    readonly property real floatingOpacity: 0.6
    // The closed island and its pills, on their own blurred wallpaper.
    readonly property real islandOpacity: 0.3
    // The rail's cards, standing on the rail's own strip of wallpaper.
    readonly property real railOpacity: 0.15
    // A context menu, over whatever window it opens on. At floatingOpacity the
    // wallpaper's tint buried the window and the menu read as a hole through
    // to the wallpaper; at railOpacity its text washed out over a light window
    // (compared side by side over a live window, 2026-12-08).
    readonly property real menuOpacity: 0.35

    readonly property color floating: Qt.alpha(glassTint, floatingOpacity)
    readonly property color island: Qt.alpha(glassTint, islandOpacity)
    // Island glass that a floating window slides under crosses over to the
    // floating material in this long, as quick as its pills fade in.
    readonly property int windowCoverDuration: 140
    // Hyprland's specialWorkspace animation, which runs dim_special in and out
    // (m_specialFade, Monitor.cpp, 0.57.2): speed 3 and md3_decel in
    // defaults/hypr/animations.lua.
    readonly property int specialDimDuration: 300
    readonly property var specialDimCurve: StyleTokens.md3DecelCurve
    // Glass that blurs the wallpaper itself (WallpaperBackdrop): about as soft
    // as Hyprland's (size 6, 3 passes).
    readonly property int wallpaperBlurMax: 48
    // GlassChip: text on a picture. Dark whatever the picture, since the text
    // on it is light.
    readonly property int glassChipBlurMax: 16
    readonly property color glassChipTint: Qt.rgba(0, 0, 0, 0.25)
    // A light rim, even all round, on every glass surface: Pond's card outline
    // colour (Daylight.qml, sidebarCardOutline), far fainter than its 0.1: at
    // 0.04 it still read as a frame round every card.
    readonly property color edge: Qt.alpha("#F9EFFF", 0.03)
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
    // Room a floating window leaves round its panel for the shadow; a window
    // cut to the panel's own size clips it into a hard, dark edge.
    readonly property int shadowRoom: shadowBlur + shadowOffset
    readonly property real hiddenScale: 0.98
    // The island's own opening: its easing and timing, so a panel that takes
    // over from the island moves the way the island does.
    readonly property int showDuration: StyleIsland.expandInDuration
    readonly property int hideDuration: StyleTokens.motionExitDuration
}
