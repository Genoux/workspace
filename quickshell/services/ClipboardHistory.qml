pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    // Written by bin/system-clipboard, which records every copy.
    readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || ShellActions.homePath + "/.local/state")
        + "/dotfiles/clipboard/history.json"
    property var entries: []
    property string error: ""
    readonly property bool busy: copyProcess.running
    signal copied()

    function refresh() {
        error = ""
        historyFile.reload()
    }

    function readHistory(text) {
        try {
            const data = JSON.parse(text).entries
            if (!Array.isArray(data))
                throw new Error("Invalid history")
            entries = data.filter(entry => typeof entry?.value === "string"
                    && (entry.filePath == null || typeof entry.filePath === "string"))
                .map(entry => ({ value: entry.value, recorded: entry.recorded, filePath: entry.filePath || "" }))
            error = ""
        } catch (_) {
            entries = []
            error = "Could not read clipboard history"
        }
    }

    function copy(entry) {
        if (!entry || busy)
            return
        error = ""
        copyProcess.payload = entry.filePath ? "" : entry.value
        copyProcess.stdinEnabled = !entry.filePath
        copyProcess.command = entry.filePath
            ? ["sh", "-c", 'exec wl-copy < "$1"', "clipboard-image", entry.filePath]
            : ["wl-copy", "--type", "text/plain;charset=utf-8"]
        copyProcess.running = true
    }

    FileView {
        id: historyFile
        path: root.historyPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.readHistory(text())
        onLoadFailed: error => {
            root.entries = []
            root.error = error === FileViewError.FileNotFound ? "" : "Clipboard history is unavailable"
        }
    }

    Process {
        id: copyProcess
        property string payload: ""
        onStarted: {
            if (stdinEnabled) {
                write(payload)
                stdinEnabled = false
            }
            payload = ""
        }
        onExited: (exitCode) => {
            if (exitCode === 0)
                root.copied()
            else
                root.error = "Could not copy this entry"
        }
    }
}
