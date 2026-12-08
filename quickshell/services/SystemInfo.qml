pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    // Chosen over ":" because several fastfetch values (kernel strings, IPs,
    // GPU names) contain colons of their own.
    readonly property string separator: "=|="

    property bool loaded: false
    property string hostname: ""
    property var hardware: []
    property var software: []
    property string uptime: ""
    property string error: ""

    Component.onCompleted: refresh()

    function refresh() {
        if (!fetchProcess.running)
            fetchProcess.running = true
    }

    function saveCache() {
        if (!loaded)
            return
        infoCache.setText(JSON.stringify({
            hostname: hostname, hardware: hardware, software: software,
            uptime: uptime,
        }))
    }

    FileView {
        id: infoCache

        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
            + "/quickshell-system-info.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text())
                if (!Array.isArray(saved.hardware) || !saved.hardware.length || !Array.isArray(saved.software))
                    return
                if (!root.loaded) {
                    root.hostname = String(saved.hostname || "")
                    root.hardware = saved.hardware
                    root.software = saved.software
                    root.uptime = String(saved.uptime || "")
                    root.loaded = true
                }
            } catch (error) {}
        }
    }

    Process {
        id: fetchProcess

        command: ["bash", "-c", `
            # --config none: the user's own fastfetch config renames keys and
            # prefixes them with tree glyphs and icons, and adds modules.
            fastfetch --config none --logo none --pipe --separator '${root.separator}' \
                --structure Title:Host:CPU:GPU:Display:Memory:OS:Kernel:WM:Uptime || exit $?
            df -h / | awk 'NR==2 {printf "Storage=|=%s / %s (%s)\\n", $3, $2, $5}'
            # The build suffix (-r1821.g136f436-1-arch) wrapped the row.
            printf 'Terminal=|=%s\\n' "$(ghostty --version | head -n 1 | cut -d- -f1)"
            # +show-config resolves config-file includes; ~/.config/ghostty/config is only a stub.
            ghostty +show-config 2>/dev/null | awk -F' *= *' '$1 == "font-family" && !family {family=$2} $1 == "font-size" {size=$2} END {if (family) printf "Font=|=%s (%spt)\\n", family, size}'
            if test -f ~/.local/state/dotfiles/theme/quickshell-colors.json; then
                printf 'Theme=|=matugen\\n'
            fi
        `]

        onExited: exitCode => {
            if (exitCode !== 0 && !root.loaded)
                root.error = "System information is unavailable. Retrying in the background."
        }

        stdout: StdioCollector {
            onStreamFinished: {
                const report = this.text
                const hardware = []
                const software = []

                for (const line of (report || "").trim().split("\n")) {
                    const parts = line.split(root.separator)
                    // The Title module prints bare "user@host" with no key.
                    if (parts.length < 2) {
                        if (line.trim())
                            root.hostname = line.trim().split("@").pop()
                        continue
                    }
                    const key = parts[0].trim()
                    // "[Discrete]", "[External]" and the like are fastfetch's
                    // own tags, noise on a page as narrow as the dock; so is the
                    // CPU's boost clock.
                    const value = parts.slice(1).join(root.separator)
                        .replace(/\s*\[[^\]]*\]/g, "")
                        .replace(/ @ [\d.]+ GHz$/, "")
                        .trim()

                    if (key === "Uptime") {
                        root.uptime = value
                        continue
                    }
                    const label = key === "Host" ? "PC"
                        : key.startsWith("GPU") ? "Graphics"
                        : key.startsWith("Display") ? "Display"
                        : key === "Window Manager" ? "Desktop" : key
                    const target = ["OS", "Kernel", "Window Manager", "Terminal", "Font", "Theme"].includes(key)
                        ? software : hardware
                    const row = { label: label, value: value }
                    const memoryIndex = hardware.findIndex(item => item.label === "Memory")
                    if (key === "Storage" && memoryIndex >= 0)
                        hardware.splice(memoryIndex, 0, row)
                    else
                        target.push(row)
                }

                if (!hardware.length)
                    return

                root.hardware = hardware
                root.software = software
                root.error = ""

                root.loaded = true
                root.saveCache()
            }
        }
    }

    Timer {
        interval: StyleTokens.pollIntervalSlow
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
