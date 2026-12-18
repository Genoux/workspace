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
    property bool checkFailed: false
    property var lastUpdate: null
    property var status: null
    property bool firstCheckDone: false
    property bool starting: false
    property bool installing: false
    property int missedPolls: 0
    property string step: ""
    property string updateError: ""
    readonly property bool updating: starting || installing
    readonly property bool busy: checking || updating
    readonly property var stage: /^(\d+)\/(\d+) (.+)$/.exec(step)
    readonly property real progress: stage ? Math.min(1, Number(stage[1]) / Number(stage[2])) : 0

    readonly property bool refreshing: statusProcess.running
    readonly property string statusPlaceholder: refreshing ? "…" : "Unavailable"
    readonly property string workspaceVersion: status?.version && status.version !== "unknown"
        ? status.version : statusPlaceholder
    readonly property bool releaseAvailable: check?.release_available === true
    readonly property int packagesPending: check?.packages_pending ?? 0
    readonly property bool updateAvailable: releaseAvailable || packagesPending > 0
    readonly property bool checking: checkProcess.running

    function refreshStatus() {
        if (!statusProcess.running)
            statusProcess.running = true
    }

    function checkNow(firstOnline = false) {
        if (busy)
            return
        checkProcess.firstOnline = firstOnline
        checkProcess.running = true
    }

    function update() {
        if (busy)
            return
        updateError = ""
        step = ""
        missedPolls = 0
        starting = true
        startProcess.running = true
    }

    function refreshProgress() {
        if (!unitProcess.running && !starting)
            unitProcess.running = true
    }

    function readUnit(output) {
        missedPolls = 0
        const state = /^ActiveState=(.*)$/m.exec(output)?.[1]
        const message = /^StatusText=(.*)$/m.exec(output)?.[1] ?? ""
        const wasInstalling = installing
        installing = ["activating", "active", "deactivating"].includes(state)
        step = installing ? message : ""
        if (state === "failed")
            updateError = message || "Update stopped. See ~/.local/state/dotfiles/update.log"
        else if (state)
            updateError = ""
        if (wasInstalling && !installing) {
            checkFile.reload()
            updateFile.reload()
            refreshStatus()
        }
    }

    function parse(text) {
        try {
            return JSON.parse(text)
        } catch (error) {
            return null
        }
    }

    FileView {
        id: checkFile

        path: `${root.stateDir}/check.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const result = root.parse(text())
            root.checkFailed = typeof result?.release_available !== "boolean"
                || !Number.isInteger(result?.packages_pending) || result.packages_pending < 0
            root.check = root.checkFailed ? null : result
        }
        onLoadFailed: root.check = null
    }

    FileView {
        id: updateFile
        path: `${root.stateDir}/update.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.lastUpdate = root.parse(text())
        onLoadFailed: root.lastUpdate = null
    }

    Process {
        id: statusProcess

        command: ["env", root.dotfiles, "status", "--json"]
        stdout: StdioCollector { id: statusOutput }
        onExited: exitCode => root.status = exitCode === 0 ? root.parse(statusOutput.text) : null
    }

    Process {
        id: checkProcess

        property bool firstOnline: false
        command: ["env", root.dotfiles, "check"].concat(firstOnline ? ["--first-online"] : [])
        onExited: exitCode => {
            if (firstOnline)
                root.firstCheckDone = exitCode === 0
            if (exitCode === 0 || (firstOnline && exitCode === 75))
                checkFile.reload()
            else
                root.checkFailed = true
            root.refreshStatus()
        }
    }

    Process {
        id: startProcess
        command: ["env", ShellActions.dotfilesBin + "system-update"]
        onExited: exitCode => {
            root.starting = false
            if (exitCode !== 0) {
                root.updateError = "Could not start the update service. Try again."
                return
            }
            root.installing = true
            root.refreshProgress()
        }
    }

    Timer {
        interval: 1000
        running: root.installing
        repeat: true
        onTriggered: root.refreshProgress()
    }

    Process {
        id: unitProcess
        command: ["systemctl", "--user", "show", "dotfiles-update.service", "--property=ActiveState,StatusText"]
        stdout: StdioCollector { id: unitOutput }
        onExited: exitCode => {
            if (root.starting)
                return
            if (exitCode === 0) {
                root.readUnit(unitOutput.text)
            } else if (root.installing) {
                root.step = "Waiting for the update service…"
                if (++root.missedPolls >= 5) {
                    root.installing = false
                    root.updateError = "Lost contact with the update service. It may still be running."
                }
            }
        }
    }
}
