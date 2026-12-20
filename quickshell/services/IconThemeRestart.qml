import QtQuick
import Quickshell
import qs.config

// Qt resolves theme icons once per process and keeps the misses (Quickshell
// 0.3.2 iconimageprovider.cpp calls QIcon::fromTheme), and nothing reachable
// from QML flushes that cache: Quickshell.reload() stays in the same process.
// So an app installed after the shell started has no icon until the shell
// restarts. Restart once when that happens, never while the session lock
// lives in this process: killing it locked crashes Hyprland's lock screen.
Timer {
    id: root

    required property bool locked
    readonly property var installedApps: IconRegistry.installedApps
    property var knownAppIds: null
    property bool restartNeeded: false

    // Lets the install finish writing its icons and the icon-theme cache.
    interval: 3000
    running: restartNeeded && !locked
    onTriggered: restart()
    onInstalledAppsChanged: inspect()
    Component.onCompleted: inspect()

    // The first scan is the baseline: an app whose icon was already missing
    // at startup is broken, not stale, and must not restart the shell forever.
    function inspect() {
        const ids = installedApps.map((app) => app.id)
        if (knownAppIds === null) {
            if (ids.length > 0)
                knownAppIds = new Set(ids)
            return
        }

        const unresolved = installedApps.filter((app) => !knownAppIds.has(app.id)
            && !app.icon.includes("/")
            && !Quickshell.hasThemeIcon(app.icon))
        ids.forEach((id) => knownAppIds.add(id))

        if (unresolved.length > 0) {
            console.log(`IconThemeRestart: restarting for ${unresolved.map((app) => app.id).join(", ")}`)
            restartNeeded = true
        }
    }

    // Spawned through Hyprland so the new shell inherits the session env the
    // icon theme depends on (QT_QPA_PLATFORMTHEME), once this process is gone:
    // with -n a new shell exits while the old one still runs.
    function restart() {
        Quickshell.execDetached([
            "sh", "-c",
            "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec hyprctl eval 'hl.exec_cmd(\"quickshell -n\")'",
            "sh", String(Quickshell.processId)
        ])
        Qt.quit()
    }
}
