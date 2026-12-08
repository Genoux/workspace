pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

// Where the floating windows are: the only windows that can leave the work
// area, into the strip the island keeps for itself.
//
// Asked of Hyprland's request socket, not read from lastIpcObject: refreshing
// that re-evaluates every binding on a window's IPC data across the shell,
// the icon lookups among them, at 30 to 100 ms a time (qmlprofiler,
// 2026-12-08). A query here took 2 ms at most. Hyprland 0.57.2 reports no
// event when a window is dragged or resized, so they are polled while a
// floating window has focus, which dragging one gives it, and every frame or
// so while it moves: at the slow rate a pill under it lagged visibly.
Singleton {
    id: root

    // Each {monitor, workspace, workspaceName, pinned, x, y, width, height},
    // in layout coordinates.
    property var windows: []
    property bool focusedFloating: false
    // The focused floating window as of the last query: the same window with
    // another geometry is being dragged or resized.
    property string focusedAddress: ""
    property string focusedGeometry: ""
    property bool dragging: false
    property string reply: ""
    // Something changed while a query was out, so its answer may predate it.
    property bool stale: false
    readonly property var windowEvents: ["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "activewindowv2", "pin"]

    // Whether a floating window shown on `screen` overlaps the rectangle,
    // given in the screen's own coordinates.
    function covers(screen, x, y, width, height) {
        const monitor = Hyprland.monitorFor(screen)
        const special = SpecialWorkspace.nameOn(screen)
        return root.windows.some(window => window.monitor === monitor?.id
            && (window.pinned || window.workspace === monitor.activeWorkspace?.id || window.workspaceName === special)
            && window.x - screen.x < x + width && x < window.x - screen.x + window.width
            && window.y - screen.y < y + height && y < window.y - screen.y + window.height)
    }

    function query() {
        if (request.connected) {
            root.stale = true
            return
        }
        root.stale = false
        root.reply = ""
        request.connected = true
    }

    function take(clients) {
        const floating = clients.filter(client => client.floating && client.mapped && !client.hidden)
        root.windows = floating.map(client => ({
            "monitor": client.monitor,
            "workspace": client.workspace.id,
            "workspaceName": client.workspace.name,
            "pinned": client.pinned,
            "x": client.at[0],
            "y": client.at[1],
            "width": client.size[0],
            "height": client.size[1]
        }))
        const focused = floating.find(client => client.focusHistoryID === 0)
        const geometry = focused ? [focused.at, focused.size].join() : ""
        if (focused && focused.address === root.focusedAddress && geometry !== root.focusedGeometry) {
            root.dragging = true
            dragSettle.restart()
        }
        root.focusedAddress = focused?.address ?? ""
        root.focusedGeometry = geometry
        root.focusedFloating = focused !== undefined
    }

    Component.onCompleted: query()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (root.windowEvents.includes(event.name))
                root.query()
        }
    }

    Timer {
        interval: root.dragging ? StyleTokens.pollIntervalDragging : StyleTokens.pollIntervalFloating
        running: root.focusedFloating
        repeat: true
        onTriggered: root.query()
    }

    Timer {
        id: dragSettle

        interval: StyleTokens.dragSettleDelay
        onTriggered: root.dragging = false
    }

    Socket {
        id: request

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket.sock`
        // Hyprland answers and hangs up. Closing first, as soon as the answer
        // parses, keeps Quickshell from logging each hang-up as a socket error.
        parser: SplitParser {
            splitMarker: ""
            onRead: data => {
                root.reply += data
                if (!/\]\s*$/.test(root.reply))
                    return
                let clients
                try {
                    clients = JSON.parse(root.reply)
                } catch (error) {
                    return
                }
                request.connected = false
                root.take(clients)
            }
        }
        onConnectedChanged: {
            if (connected) {
                write("j/clients")
                flush()
            } else if (root.stale) {
                Qt.callLater(root.query)
            }
        }
    }
}
