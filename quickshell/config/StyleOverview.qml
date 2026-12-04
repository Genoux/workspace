pragma Singleton

import Quickshell

import QtQuick
import qs

// The overview keeps its own geometry and motion (see DESIGN.md, Known
// divergences); only the colours come from the palette.
Singleton {
    readonly property color backdrop: Colors.base00

    // Room for workspace_count (10, config/workspaces.lua) with spare tiles
    // to drop onto; rows follow columns, so the grid is square.
    readonly property int columns: 4
    readonly property int tileGap: 5
    // The key that picks each tile: with the grid starting at workspace 1,
    // digits pick 1-10 and letters 11-16.
    readonly property string tileShortcuts: "1234567890abcdefghijklmnopqrstuv"

    readonly property color tileFill: Colors.base01
    // State is a white backdrop over the tile, no rings: full under the
    // pointer, a fraction of it on the current workspace.
    readonly property color stateTint: StyleTokens.alphaActive
    readonly property real currentTintLevel: 0.4
    readonly property int hoverDuration: 150

    readonly property int labelSize: 40
    readonly property int labelFontSize: 16
    readonly property color labelFill: StyleTokens.surfaceAlpha(Colors.base00, 0.7)
    readonly property color labelText: Colors.base07
    readonly property int nameGap: StyleTokens.space6
    readonly property int nameHeight: 22
    readonly property int namePaddingH: StyleTokens.space8
    readonly property int nameFontSize: StyleTokens.fontSizeSm

    readonly property color windowUnderlay: Colors.base00
    readonly property color fallbackFill: StyleTokens.alphaLight
    readonly property int fallbackIconSize: 32
    // Long enough that a window being torn down is gone before the retry.
    // Window events arrive in bursts (open, then move, then title); one IPC
    // refresh after they stop.
    readonly property int windowEventRefreshDelay: 50
    // Hyprland re-tiles a hidden workspace a moment after the window event that
    // changed it; a second refresh this much later reads the settled layout.
    readonly property int lateGeometryRefreshDelay: 400
    // Two frames: the layer's keyboard release is a surface commit, the switch
    // an IPC call on another socket, so the switch waits for the commit. Well
    // inside the zoom-in, which covers the screen while it happens.
    readonly property int focusReleaseDelay: 32
    // A resize ends a capture, and a replacement only lands once the app has
    // redrawn at its new size. Retried on the drop settle's 75ms tick for
    // about 1.5s; three retries 16ms apart were spent before any app redrew.
    readonly property int recaptureDelay: 75
    readonly property int recaptureAttempts: 20
    // Stacking in the grid: tile backgrounds at 0, window slots above them
    // (floating ones a band higher, ordered by focus history within each
    // band), then every tile's chrome. The bands outnumber any window count.
    readonly property int windowLayerZ: 1000
    // Bands above tiled windows, as Hyprland stacks them: a maximized window
    // over the tiled ones, floating windows over that, a fullscreen window
    // over everything.
    readonly property int maximizedLayerOffset: 250
    readonly property int floatingLayerOffset: 500
    readonly property int fullscreenLayerOffset: 1000
    readonly property int chromeLayerZ: 3000

    // A drop's re-tile glide, on the `windows` curve. Short: the zoom's 300ms
    // kept the frozen frame up longer than the app needed to redraw.
    readonly property int retileDuration: 150
    // One frame for a drop's held snapshots to render before the move.
    readonly property int snapshotLeadDelay: 16
    // How close a capture's proportions must be to its window's box to count
    // as redrawn at the new size. The app's first redraw lands within 1.3%
    // (966 against 953 wide at 1032 high) and its last steps are better seen
    // live; a stale buffer is off by about 100%.
    readonly property real settledAspectTolerance: 0.02

    // After a drop: 8 ticks of 75ms, re-reading positions with both
    // workspaces live, while the apps redraw at their new sizes.
    readonly property int settleTicks: 8
    readonly property int settleTickInterval: 75
    // The dragged window's stand-in under the pointer.
    readonly property color dragProxy: StyleTokens.surfaceAlpha(Colors.base02, 0.75)

    // Hyprland's own `windows` animation, which animations.lua sets to speed 3
    // (300ms) on md3_decel, both ways, so the zoom moves as windows do. Gentler
    // curves (ease-in-out, easeOutQuad) read as slow; md3_decel's first try
    // only felt wrong through the per-frame relayout's stutter.
    readonly property int zoomOutDuration: 300
    readonly property int zoomInDuration: 300
    readonly property var zoomCurve: [0.05, 0.7, 0.1, 1, 1, 1]
    // The zoom tile's captures restart as the overview is asked for, and its first
    // frame waits until each has a current frame, checked every poll, for at
    // most the timeout. A 50ms fixed wait still showed the last opening's frame.
    readonly property int primePollInterval: 8
    readonly property int primeTimeout: 200
}
