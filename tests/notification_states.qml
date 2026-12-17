import QtQuick
import Quickshell
import Quickshell.Io
import qs.rail
import qs.services as Services

ShellRoot {
    id: root

    readonly property var center: Services.NotificationCenter
    readonly property var live: Services.Notifications

    RailPanel {
        id: rail
        targetScreen: Quickshell.screens[0]
        onOpenRequested: active = true
        onCloseRequested: active = false
    }

    Process {
        id: sender
        stderr: SplitParser { onRead: data => console.error(data) }
        command: ["sh", "-ec", "id=$(notify-send -p -t 60000 -a Notes Original); notify-send -t 60000 -a Notes -r \"$id\" Edited 'New body'"]
        onExited: code => {
            if (code === 0)
                check.start()
            else {
                console.error("notify-send failed", code)
                Qt.quit()
            }
        }
    }

    Timer {
        interval: 150
        running: root.live.notifications.length === 0 && root.center.restored
        repeat: false
        onTriggered: {
            rail.requestPage("notifications")
            sender.running = true
        }
    }

    Timer {
        id: check
        interval: 100
        onTriggered: {
            const rows = root.center.entries
            if (rows.length !== 1 || rows[0].summary !== "Edited" || rows[0].body !== "New body" || !root.center.hasUnseen) {
                console.error("Unexpected notification history", JSON.stringify(rows))
                Qt.quit()
                return
            }
            rail.requestPage("system")
            afterSwitch.start()
        }
    }

    Timer {
        id: afterSwitch
        interval: 100
        onTriggered: {
            if (root.center.hasUnseen || root.live.notifications.length !== 1) {
                console.error("Leaving the active page did not mark the live entry seen")
                Qt.quit()
                return
            }
            root.center.clear()
            if (!root.center.entries.length && !root.live.visible)
                console.log("Notification states passed")
            Qt.quit()
        }
    }
}
