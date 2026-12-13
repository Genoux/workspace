pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// What `dotfiles check` and `dotfiles update` last recorded, read live from
// ~/.local/state/dotfiles, plus `dotfiles status --json` fetched on demand.
// The shell only reads state and launches commands; the engine does the work.
Singleton {
    id: root

    readonly property string stateDir: `${ShellActions.homePath}/.local/state/dotfiles`
    readonly property string dotfiles: `${ShellActions.homePath}/.local/share/dotfiles/bin/dotfiles`

    // Set from each FileView's loaded() signal: text() read right after
    // reload() still holds the previous contents (reload is asynchronous).
    property var check: null
    property var lastUpdate: null
    property var status: null

    readonly property string workspaceVersion: status?.version && status.version !== "unknown"
        ? status.version : (statusProcess.running ? "…" : "Unavailable")
    readonly property bool releaseAvailable: check?.release_available === true
    readonly property int packagesPending: check?.packages_pending ?? 0
    readonly property bool updateAvailable: releaseAvailable || packagesPending > 0
    readonly property bool checking: checkProcess.running

    signal toggleRequested(var targetScreen)

    function toggle() {
        toggleRequested(ShellActions.focusedScreen())
    }

    function refreshStatus() {
        if (!statusProcess.running)
            statusProcess.running = true
    }

    function checkNow() {
        if (!checkProcess.running)
            checkProcess.running = true
    }

    function update() {
        ShellActions.run("system-update")
    }

    function parse(text) {
        try {
            return JSON.parse(text)
        } catch (error) {
            return null
        }
    }

    FileView {
        path: `${root.stateDir}/check.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.check = root.parse(text())
        onLoadFailed: root.check = null
    }

    FileView {
        path: `${root.stateDir}/update.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.lastUpdate = root.parse(text())
        onLoadFailed: root.lastUpdate = null
    }

    Process {
        id: statusProcess

        command: [root.dotfiles, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.status = JSON.parse(text)
                } catch (error) {
                    root.status = null
                }
            }
        }
    }

    Process {
        id: checkProcess

        command: [root.dotfiles, "check"]
        onExited: root.refreshStatus()
    }
}
