import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services as Services

// One per screen; every screen opens at once and shows its own grid.
//
// Mapped for the whole session, transparent and click-through while closed:
// a window mapped on demand starts its zoom before its tiles and captures
// exist, so the first frames of the zoom-out were empty.
PanelWindow {
    id: root

    required property var screen

    readonly property var monitor: Hyprland.monitorFor(root.screen)
    readonly property bool focusedScreen: root.monitor?.focused ?? false
    readonly property int activeId: root.monitor?.activeWorkspace?.id ?? 1
    // This window's top-left in Hyprland's layout coordinates, the space a
    // drag's global position is reported in.
    readonly property point windowOrigin: Qt.point(root.monitor?.x ?? 0, root.monitor?.y ?? 0)
    readonly property point dragLocal: Qt.point(Services.Overview.dragPoint.x - root.windowOrigin.x, Services.Overview.dragPoint.y - root.windowOrigin.y)
    readonly property bool dragHere: Services.Overview.dragToplevel !== null
        && root.dragLocal.x >= 0 && root.dragLocal.x < root.width
        && root.dragLocal.y >= 0 && root.dragLocal.y < root.height
    readonly property int dropIndex: root.dragHere ? root.tileAt(root.dragLocal) : -1
    readonly property int columns: StyleOverview.columns
    readonly property int tileCount: columns * columns

    // The grid is laid out once and the zoom is a single scale and translate
    // over it, interpolated linearly in scale and position. Tiles keep the screen's aspect, so at progress 0 the zoom
    // tile is exactly the screen on both axes, and its full-resolution
    // textures are drawn 1:1. Rejected: re-laying out the grid every frame at
    // an animated size, which resized every tile,
    // capture and clip each frame and stuttered.
    readonly property rect zoomBox: tileBox(root.zoomIndex)
    readonly property real zoomScale: root.width / root.zoomBox.width
    readonly property real gridScale: zoomScale + (1 - zoomScale) * root.progress
    readonly property real gridOffsetX: -root.zoomBox.x * zoomScale * (1 - root.progress)
    readonly property real gridOffsetY: -root.zoomBox.y * zoomScale * (1 - root.progress)

    // Frozen at open, so a switch during the closing zoom cannot reshuffle the grid.
    property int firstId: 1
    // The workspace the overview opened from, the one whose tile stays live.
    property int openedId: 1
    property int selectedIndex: 0
    // The tile the zoom runs from and into.
    property int zoomIndex: 0
    // 0 is that tile filling the screen, 1 is the whole grid.
    property real progress: 0
    // Input taken; true from the request until the zoom-in ends.
    property bool displayed: false
    // Drawn on screen; false through the prime, so the first frame is current.
    property bool shown: false
    property real primeStarted: 0
    property int wallpaperRevision: 0

    // Tiles keep the screen's aspect, so the zoom maps one exactly onto it.
    readonly property size tileSize: {
        const gap = StyleOverview.tileGap
        const aspect = root.width / root.height
        const maxWidth = (root.width - gap * (columns - 1)) / columns
        const maxHeight = (root.height - gap * (columns - 1)) / columns
        return maxWidth / maxHeight > aspect
            ? Qt.size(maxHeight * aspect, maxHeight)
            : Qt.size(maxWidth, maxWidth / aspect)
    }

    function tileBox(index) {
        const gap = StyleOverview.tileGap
        const gridWidth = columns * tileSize.width + (columns - 1) * gap
        const gridHeight = columns * tileSize.height + (columns - 1) * gap
        return Qt.rect(
            (root.width - gridWidth) / 2 + (index % columns) * (tileSize.width + gap),
            (root.height - gridHeight) / 2 + Math.floor(index / columns) * (tileSize.height + gap),
            tileSize.width,
            tileSize.height)
    }

    // A drag only happens with the grid fully open, where its transform is
    // the identity, so tile boxes are hit-tested as laid out.
    function tileAt(point) {
        for (let index = 0; index < tileCount; index++) {
            const box = tileBox(index)
            if (point.x >= box.x && point.x < box.x + box.width && point.y >= box.y && point.y < box.y + box.height)
                return index
        }
        return -1
    }

    function indexOf(workspaceId) {
        const index = workspaceId - firstId
        return index >= 0 && index < tileCount ? index : -1
    }

    function slots() {
        return Array.from({ length: windowRepeater.count }, (_, index) => windowRepeater.itemAt(index))
            .filter(slot => slot?.visible)
    }

    function slotsOn(workspaceId) {
        return slots().filter(slot => slot.toplevel.workspace?.id === workspaceId)
    }

    // The topmost window under a point in grid coordinates.
    function windowUnder(point) {
        const hit = slots()
            .filter(slot => {
                const box = slot.windowBox
                return point.x >= Math.max(box.x, slot.x) && point.x < Math.min(box.x + box.width, slot.x + slot.width)
                    && point.y >= Math.max(box.y, slot.y) && point.y < Math.min(box.y + box.height, slot.y + slot.height)
            })
            .sort((left, right) => right.z - left.z)[0]
        return hit ? { toplevel: hit.toplevel, box: hit.windowBox } : null
    }

    function open() {
        closing.stop()
        displayed = true
        // Reopened during the zoom-in: zoom back out from where it is.
        if (shown) {
            opening.restart()
            return
        }

        openedId = activeId
        firstId = Services.Overview.firstWorkspaceId(activeId, tileCount)
        zoomIndex = Math.max(0, indexOf(activeId))
        selectedIndex = zoomIndex
        progress = 0
        // One snapshot per window per opening. The zoom tile's start fresh and gate the first
        // frame; the rest update in place, never blanking to icons.
        slots().forEach(slot => slot.toplevel.workspace?.id === openedId ? slot.thumb.refresh() : slot.thumb.update())
        primeStarted = Date.now()
        prime.restart()
    }

    function close() {
        if (prime.running) {
            prime.stop()
            finishClose()
            return
        }

        opening.stop()
        const ownsTarget = Services.Overview.targetMonitor === root.monitor?.name
        const target = ownsTarget ? indexOf(Services.Overview.targetWorkspace) : -1
        zoomIndex = target >= 0 ? target : Math.max(0, indexOf(activeId))
        closing.restart()
    }

    function finishClose() {
        shown = false
        displayed = false
        Services.Overview.finishClose()
    }

    function choose(index) {
        Services.Overview.goToWorkspace(root.monitor, firstId + index)
    }

    function moveSelection(columnStep, rowStep) {
        const column = Math.min(columns - 1, Math.max(0, selectedIndex % columns + columnStep))
        const row = Math.min(columns - 1, Math.max(0, Math.floor(selectedIndex / columns) + rowStep))
        selectedIndex = row * columns + column
    }

    screen: root.screen
    color: StyleTokens.transparent
    // Ignore: each tile is the whole screen in miniature, island strip
    // included, so the zoom is the real screen shrinking into its tile. The
    // island stays where it is, covered from the first frame to the last.
    exclusionMode: ExclusionMode.Ignore
    mask: root.displayed ? null : passthrough

    WlrLayershell.layer: WlrLayer.Overlay
    // Released the moment a choice is made, not when the zoom ends; see
    // Overview.switchUnderneath.
    WlrLayershell.keyboardFocus: root.displayed && Services.Overview.visible && root.focusedScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Load-bearing: matched by the quickshell-overview layer rule in windowrules.lua.
    WlrLayershell.namespace: "quickshell-overview"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Region {
        id: passthrough
    }

    Connections {
        target: Services.Overview

        function onVisibleChanged() {
            if (Services.Overview.visible)
                root.open()
            else
                root.close()
        }

        // Every monitor hears the drop; only the one under the pointer acts.
        function onDragDropped(globalPoint) {
            const local = Qt.point(globalPoint.x - root.windowOrigin.x, globalPoint.y - root.windowOrigin.y)
            if (local.x < 0 || local.x >= root.width || local.y < 0 || local.y >= root.height)
                return
            const index = root.tileAt(local)
            if (index >= 0)
                Services.Overview.moveWindow(Services.Overview.dragToplevel, root.firstId + index)
        }
    }

    Timer {
        id: prime

        interval: StyleOverview.primePollInterval
        repeat: true
        onTriggered: {
            const fresh = root.slotsOn(root.openedId).every(slot => slot.thumb.fresh)
            if (!fresh && Date.now() - root.primeStarted < StyleOverview.primeTimeout)
                return

            stop()
            root.shown = true
            opening.restart()
        }
    }

    // No `from`: an interrupted open or close continues from where it is.
    // No fade at either end: the first and last frames are the
    // zoom tile filling the screen, which is what is on screen.
    NumberAnimation {
        id: opening

        target: root
        property: "progress"
        to: 1
        duration: StyleOverview.zoomOutDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: StyleOverview.zoomCurve
    }

    NumberAnimation {
        id: closing

        target: root
        property: "progress"
        to: 0
        duration: StyleOverview.zoomInDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: StyleOverview.zoomCurve
        onFinished: root.finishClose()
    }

    // A swap writes the new wallpaper over the same path; decoding on the
    // first change would read a half-written image.
    FileView {
        path: StyleTokens.wallpaperPath
        preload: false
        watchChanges: true
        printErrors: false
        onFileChanged: wallpaperSettle.restart()
    }

    Timer {
        id: wallpaperSettle

        interval: StyleIsland.wallpaperSettleDelay
        onTriggered: root.wallpaperRevision++
    }

    Item {
        id: content

        anchors.fill: parent
        // Opacity rather than visible: captures were measured to still arrive
        // at opacity 0, so the tiles keep current frames while closed.
        opacity: root.shown ? 1 : 0

        Rectangle {
            anchors.fill: parent
            color: StyleOverview.backdrop
        }

        Item {
            id: grid

            anchors.fill: parent
            focus: true
            transform: [
                Scale {
                    xScale: root.gridScale
                    yScale: root.gridScale
                },
                Translate {
                    x: root.gridOffsetX
                    y: root.gridOffsetY
                }
            ]

            Keys.onPressed: (event) => {
                if (!Services.Overview.visible)
                    return

                const keyIndex = StyleOverview.tileShortcuts.indexOf(event.text.toLowerCase())
                if (event.key === Qt.Key_Escape)
                    Services.Overview.close()
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                    root.choose(root.selectedIndex)
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H)
                    root.moveSelection(-1, 0)
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L)
                    root.moveSelection(1, 0)
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
                    root.moveSelection(0, -1)
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
                    root.moveSelection(0, 1)
                else if (event.text.length === 1 && keyIndex >= 0 && keyIndex < root.tileCount)
                    root.choose(keyIndex)
                else
                    return
                event.accepted = true
            }

            Repeater {
                id: tileRepeater

                model: root.tileCount

                WorkspaceTile {
                    required property int index

                    readonly property rect box: root.tileBox(index)

                    // Unrounded: the zoom maps this exact box onto the screen.
                    x: box.x
                    y: box.y
                    width: box.width
                    height: box.height
                    screenSize: Qt.size(root.screen.width, root.screen.height)
                    wallpaperRevision: root.wallpaperRevision
                }
            }

            Repeater {
                id: windowRepeater

                // ScriptModel diffs by identity, so a slot and its capture
                // survive IPC refreshes and a change of workspace alike.
                model: ScriptModel {
                    values: Hyprland.toplevels.values.filter(toplevel => toplevel.wayland)
                }

                WindowSlot {
                    required property var modelData

                    readonly property int workspaceId: modelData.workspace?.id ?? -1
                    readonly property int tileIndex: root.indexOf(workspaceId)

                    toplevel: modelData
                    monitor: root.monitor
                    inGrid: tileIndex >= 0
                    tileBox: root.tileBox(Math.max(0, tileIndex))
                    scaleFactor: root.tileSize.width / root.width
                    live: root.displayed && (workspaceId === root.openedId || hold)
                    hold: Services.Overview.settlingWorkspaces.includes(workspaceId)
                    // Above every tile background and below every tile's
                    // chrome, in Hyprland's stacking bands (StyleOverview);
                    // focus history orders within each. Hyprland's fullscreen
                    // is 1 for maximized and 2 for fullscreen.
                    z: StyleOverview.windowLayerZ - (ipc?.focusHistoryID ?? 0)
                        + (ipc?.fullscreen === 2 ? StyleOverview.fullscreenLayerOffset
                            : ipc?.floating ? StyleOverview.floatingLayerOffset
                            : ipc?.fullscreen === 1 ? StyleOverview.maximizedLayerOffset
                            : 0)
                }
            }

            Repeater {
                model: root.tileCount

                TileChrome {
                    required property int index

                    readonly property rect box: root.tileBox(index)

                    x: box.x
                    y: box.y
                    width: box.width
                    height: box.height
                    z: StyleOverview.chromeLayerZ
                    label: String(root.firstId + index)
                    name: {
                        const workspaceId = root.firstId + index
                        const workspace = Hyprland.workspaces.values.find(candidate => candidate.id === workspaceId)
                        return workspace && workspace.name !== String(workspaceId) ? workspace.name : ""
                    }
                    zoomProgress: root.progress
                    interactive: Services.Overview.visible
                    current: root.firstId + index === root.activeId
                    // While dragging, the backdrop marks where a drop would land.
                    selected: Services.Overview.dragToplevel ? index === root.dropIndex : index === root.selectedIndex
                }
            }
        }

        // The dragged window: a translucent box at its size
        // in the grid, held where it was grabbed, drawn by whichever monitor
        // the pointer is over. A box rather than a second capture: nothing to
        // load, so it is under the pointer from the first frame.
        Rectangle {
            readonly property var windowSize: Services.Overview.dragToplevel?.lastIpcObject?.size ?? [0, 0]
            readonly property real tileScale: root.tileSize.width / root.width

            visible: root.dragHere
            x: root.dragLocal.x - width * Services.Overview.dragGrab.x
            y: root.dragLocal.y - height * Services.Overview.dragGrab.y
            width: windowSize[0] * tileScale
            height: windowSize[1] * tileScale
            color: StyleOverview.dragProxy
        }

        // All pointer input for the overview, in one
        // owner that hit-tests tiles and windows itself. Per-thumbnail mouse
        // areas, nested in the zooming grid, lost a drag partway through.
        MouseArea {
            id: pointer

            property point pressPoint: Qt.point(0, 0)
            property var pressWindow: null
            property bool dragging: false

            function globalPoint(mouse) {
                return Qt.point(root.windowOrigin.x + mouse.x, root.windowOrigin.y + mouse.y)
            }

            anchors.fill: parent
            // Only once the grid is fully open, where its transform is the
            // identity and tile boxes are hit-tested as laid out.
            enabled: Services.Overview.visible && root.shown && root.progress === 1
            hoverEnabled: true
            preventStealing: true
            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            onPositionChanged: (mouse) => {
                const point = Qt.point(mouse.x, mouse.y)
                if (!pressed) {
                    const index = root.tileAt(point)
                    if (index >= 0)
                        root.selectedIndex = index
                    return
                }
                if (!dragging) {
                    if (!pressWindow || Math.hypot(point.x - pressPoint.x, point.y - pressPoint.y) < Qt.styleHints.startDragDistance)
                        return
                    dragging = true
                    const box = pressWindow.box
                    Services.Overview.beginDrag(pressWindow.toplevel, globalPoint(mouse),
                        Qt.point((pressPoint.x - box.x) / box.width, (pressPoint.y - box.y) / box.height))
                }
                Services.Overview.moveDrag(globalPoint(mouse))
            }
            onPressed: (mouse) => {
                pressPoint = Qt.point(mouse.x, mouse.y)
                pressWindow = root.windowUnder(pressPoint)
                dragging = false
            }
            onReleased: (mouse) => {
                if (dragging) {
                    dragging = false
                    Services.Overview.endDrag()
                    return
                }
                const index = root.tileAt(Qt.point(mouse.x, mouse.y))
                if (pressWindow)
                    Services.Overview.goToWindow(root.monitor, pressWindow.toplevel)
                else if (index >= 0)
                    root.choose(index)
                else
                    Services.Overview.close()
            }
            onCanceled: {
                dragging = false
                Services.Overview.dragToplevel = null
            }
        }
    }
}
