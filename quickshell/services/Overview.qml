pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.config

// The workspace overview's state. Workspaces and windows are always read live
// from Hyprland; nothing here keeps a copy of them.
Singleton {
    id: root

    property bool visible: false
    // Where the closing zoom lands: the chosen workspace on the monitor that
    // owns it. Every other monitor zooms back into its own active workspace.
    property string targetMonitor: ""
    property int targetWorkspace: 0
    property bool animationsSuspended: false
    property string pendingSwitch: ""

    // A shell that died or reloaded mid-zoom never reached finishClose, and
    // the suspend lives in Hyprland's Lua module, so it outlives the shell:
    // animations would stay off. Resuming at start is a no-op when nothing
    // is suspended.
    Component.onCompleted: ShellActions.dispatchLua(`function() require("actions.workspaces").resumeAnimations() end`)

    // A window's preview needs its geometry, which only arrives with an IPC
    // refresh, so it is kept current on every window event, open or closed:
    // refreshing only while open left a window that re-tiled while closed at
    // its old size. Batched, so a burst costs one refresh, then repeated once
    // late, because Hyprland re-tiles a hidden workspace after the event.
    readonly property var windowEvents: ["openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode", "fullscreen"]

    function refreshGeometry() {
        windowEventRefresh.restart()
        lateGeometryRefresh.restart()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (root.windowEvents.includes(event.name))
                root.refreshGeometry()
        }
    }

    Timer {
        id: windowEventRefresh

        interval: StyleOverview.windowEventRefreshDelay
        onTriggered: Hyprland.refreshToplevels()
    }

    Timer {
        id: lateGeometryRefresh

        interval: StyleOverview.lateGeometryRefreshDelay
        onTriggered: Hyprland.refreshToplevels()
    }

    // A window being dragged between workspaces. The pressed thumbnail keeps
    // the pointer grab and reports global positions here, so every monitor's
    // overview can draw the dragged window and find the tile under it; one
    // path serves a drop on the same monitor and on another.
    property var dragToplevel: null
    property point dragPoint: Qt.point(0, 0)
    // Where in the window the pointer took hold, as fractions of its size.
    property point dragGrab: Qt.point(0, 0)

    signal dragDropped(point globalPoint)

    function beginDrag(toplevel, globalPoint, grab) {
        dragGrab = grab
        dragPoint = globalPoint
        dragToplevel = toplevel
    }

    function moveDrag(globalPoint) {
        dragPoint = globalPoint
    }

    function endDrag() {
        if (!dragToplevel)
            return
        dragDropped(dragPoint)
        dragToplevel = null
    }

    // The two workspaces a drop re-tiles, while they settle: their windows are
    // captured live, so each app is seen redrawing at its new size.
    property var settlingWorkspaces: []
    property int settleTicks: 0
    property string pendingMove: ""

    // A silent move with animations suspended, so its geometry is final at
    // once; then positions are re-read every tick and both workspaces stay
    // live while the apps redraw at their new sizes.
    function moveWindow(toplevel, workspaceId) {
        const address = toplevel?.lastIpcObject?.address
        const sourceId = toplevel?.workspace?.id
        if (!address || sourceId === workspaceId)
            return
        // Holding first: every window on both workspaces freezes the frame it
        // shows now, and that snapshot must render before the move resizes
        // them and ends their captures, so the move waits a couple of frames.
        settlingWorkspaces = [sourceId, workspaceId]
        settleTicks = StyleOverview.settleTicks
        pendingMove = `function() local workspaces = require("actions.workspaces"); workspaces.suspendAnimations(); hl.dispatch(hl.dsp.window.move({ workspace = ${workspaceId}, window = ${ShellActions.quoteLuaString(`address:${address}`)}, follow = false })); workspaces.resumeAnimations() end`
        moveAfterSnapshot.restart()
    }

    Timer {
        id: moveAfterSnapshot

        interval: StyleOverview.snapshotLeadDelay
        onTriggered: {
            ShellActions.dispatchLua(root.pendingMove)
            root.pendingMove = ""
            Hyprland.refreshToplevels()
            settleTick.restart()
        }
    }

    Timer {
        id: settleTick

        interval: StyleOverview.settleTickInterval
        repeat: true
        onTriggered: {
            Hyprland.refreshToplevels()
            root.settleTicks--
            if (root.settleTicks > 0)
                return
            stop()
            root.settlingWorkspaces = []
        }
    }


    function open() {
        PopoverCoordinator.closeCurrent()
        // Window geometry (`at`, `size`) can change without an IPC event, so
        // the cached objects are refreshed now and once more late.
        Hyprland.refreshToplevels()
        lateGeometryRefresh.restart()
        targetMonitor = ""
        targetWorkspace = 0
        visible = true
    }

    function close() {
        dragToplevel = null
        visible = false
    }

    function toggle() {
        if (visible)
            close()
        else
            open()
    }

    // The grid's first id. Fixed at 1, so tile N is always workspace N: a
    // grid centred on the active workspace slid with it, and the same tile
    // stood for a different workspace from one opening to the next. It moves
    // only to keep an active workspace beyond the last tile on the grid.
    function firstWorkspaceId(activeId, tileCount) {
        return Math.max(1, activeId - tileCount + 1)
    }

    function windowsOn(workspaceId) {
        return Hyprland.toplevels.values.filter(toplevel => toplevel.workspace?.id === workspaceId)
    }

    // The switch runs as the zoom-in starts, under the
    // overview, with animations held off until the zoom has finished
    // (finishClose), so no workspace slide can show once the overlay is gone.
    function goToWorkspace(monitor, workspaceId) {
        switchUnderneath(monitor, workspaceId, `workspaces.switch(${workspaceId})`)
    }

    function goToWindow(monitor, toplevel) {
        const address = toplevel?.lastIpcObject?.address
        if (address)
            switchUnderneath(monitor, toplevel.workspace?.id ?? 0, `hl.dispatch(hl.dsp.focus({ window = ${ShellActions.quoteLuaString(`address:${address}`)} }))`)
    }

    // Closing first drops the overview's exclusive keyboard focus. While it is
    // held, Hyprland refuses focus to every window ("Refusing a keyboard focus
    // to a window because of an exclusive ls"), so the switch landed with the
    // old window still focused, and releasing the keyboard afterwards refocused
    // it and slid back to its workspace. The switch waits for the release.
    function switchUnderneath(monitor, workspaceId, luaAction) {
        targetMonitor = monitor?.name ?? ""
        targetWorkspace = workspaceId
        animationsSuspended = true
        pendingSwitch = `function() local workspaces = require("actions.workspaces"); workspaces.suspendAnimations(); ${luaAction} end`
        close()
        switchAfterFocusRelease.restart()
    }

    Timer {
        id: switchAfterFocusRelease

        interval: StyleOverview.focusReleaseDelay
        onTriggered: {
            ShellActions.dispatchLua(root.pendingSwitch)
            root.pendingSwitch = ""
        }
    }

    // Every monitor's overview reports here once its zoom-in has finished.
    function finishClose() {
        if (!animationsSuspended || visible)
            return
        animationsSuspended = false
        ShellActions.dispatchLua(`function() require("actions.workspaces").resumeAnimations() end`)
    }
}
