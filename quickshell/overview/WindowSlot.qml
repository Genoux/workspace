import QtQuick
import qs.config

// One window, placed in the tile of whichever workspace holds it and clipped
// to that tile. All windows of a monitor share one layer of slots, so a window
// dropped on another workspace keeps its slot and its capture and only moves;
// per-tile thumbnails were destroyed and rebuilt empty, showing the app icon.
Item {
    id: root

    required property var toplevel
    required property var monitor
    // The tile of the window's workspace, or none outside the grid.
    required property bool inGrid
    required property rect tileBox
    // Tile pixels per screen pixel.
    required property real scaleFactor
    required property bool live
    required property bool hold

    readonly property var ipc: root.toplevel.lastIpcObject
    readonly property alias thumb: thumb
    // The window's box in grid coordinates.
    readonly property rect windowBox: Qt.rect(root.x + thumb.x, root.y + thumb.y, thumb.width, thumb.height)

    visible: root.inGrid && !!root.ipc?.at
    x: root.tileBox.x
    y: root.tileBox.y
    width: root.tileBox.width
    height: root.tileBox.height
    clip: true

    WindowThumb {
        id: thumb

        readonly property var windowAt: root.ipc?.at ?? [0, 0]
        readonly property var windowSize: root.ipc?.size ?? [0, 0]

        toplevel: root.toplevel
        live: root.live
        hold: root.hold
        x: (windowAt[0] - (root.monitor?.x ?? 0)) * root.scaleFactor
        y: (windowAt[1] - (root.monitor?.y ?? 0)) * root.scaleFactor
        width: windowSize[0] * root.scaleFactor
        height: windowSize[1] * root.scaleFactor

        // A drop's re-tile glides on Hyprland's own `windows` animation, as
        // the desktop resizes a re-tiled window, instead of landing in one
        // frame. Gated on hold, which is set before the move, so the gate is
        // already up when the new geometry arrives.
        Behavior on x {
            enabled: root.hold

            NumberAnimation {
                duration: StyleOverview.retileDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: StyleOverview.zoomCurve
            }
        }

        Behavior on y {
            enabled: root.hold

            NumberAnimation {
                duration: StyleOverview.retileDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: StyleOverview.zoomCurve
            }
        }

        Behavior on width {
            enabled: root.hold

            NumberAnimation {
                duration: StyleOverview.retileDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: StyleOverview.zoomCurve
            }
        }

        Behavior on height {
            enabled: root.hold

            NumberAnimation {
                duration: StyleOverview.retileDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: StyleOverview.zoomCurve
            }
        }
    }
}
