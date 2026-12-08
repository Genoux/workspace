pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Which special workspace each monitor shows, and how far Hyprland dims what
// is under it (decoration:dim_special). Glass that draws its own copy of the
// wallpaper over that dim, as WallpaperBackdrop does, has to apply it itself.
Singleton {
    id: root

    // Monitor name to the shown special workspace's name, "" for none.
    property var shownOn: ({})
    property real dim: 0

    function isShownOn(screen) {
        return root.nameOn(screen) !== ""
    }

    function nameOn(screen) {
        return screen ? root.shownOn[screen.name] ?? "" : ""
    }

    function setShown(monitorName, workspaceName) {
        root.shownOn = Object.assign({}, root.shownOn, { [monitorName]: workspaceName })
    }

    Component.onCompleted: {
        Hyprland.monitors.values.forEach(monitor => root.setShown(monitor.name, monitor.lastIpcObject?.specialWorkspace?.name ?? ""))
        dimQuery.running = true
    }

    // activespecial>>WORKSPACE,MONITOR, with an empty workspace when it closes.
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "activespecial")
                return
            const [workspaceName, monitorName] = event.data.split(",")
            root.setShown(monitorName, workspaceName)
        }
    }

    Process {
        id: dimQuery

        command: ["hyprctl", "getoption", "decoration:dim_special", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root.dim = JSON.parse(text).float ?? 0
        }
    }
}
