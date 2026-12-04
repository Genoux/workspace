pragma Singleton

import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import qs.config

// Which windows a workspace holds, and the icon each one is shown by. Shared by
// the wide bar's workspace pills and the island's workspace dots.
Singleton {
    function windowsOf(workspace) {
        if (!workspace || !workspace.toplevels || !workspace.toplevels.values)
            return []

        return workspace.toplevels.values.filter((toplevel) => {
            return toplevel && toplevel.workspace && toplevel.workspace.id === workspace.id
        })
    }

    function normalizedTerms(values) {
        const seen = {}
        const terms = []
        const genericTerms = new Set(["chrome", "chromium", "default"])

        for (const value of values) {
            const normalized = String(value || "").toLowerCase().trim()
            const parts = [normalized].concat(normalized.split(/[._\s-]+/))

            for (const term of parts) {
                if (term.length <= 2 || genericTerms.has(term) || seen[term])
                    continue

                seen[term] = true
                terms.push(term)
            }
        }

        return terms
    }

    function trayItemForToplevel(toplevel) {
        if (!toplevel)
            return null

        const ipc = toplevel.lastIpcObject || {}
        // Class only, for the reason spelled out in TrayFocus: a window title is
        // content, so matching it against a tray item's name lends one app's
        // icon to any window that mentions it. Without a tray match this falls
        // through to IconRegistry below, which is the ordinary path anyway.
        const windowTerms = normalizedTerms([
            IconRegistry.className(toplevel),
            ipc.initialClass
        ])

        if (!windowTerms.length)
            return null

        return SystemTray.items.values.find((item) => {
            const trayTerms = normalizedTerms([item.id, item.title, item.tooltipTitle])
            return windowTerms.some((windowTerm) => {
                return trayTerms.some((trayTerm) => {
                    return windowTerm === trayTerm
                        || windowTerm.includes(trayTerm)
                        || trayTerm.includes(windowTerm)
                })
            })
        }) || null
    }

    function iconFor(toplevel) {
        const trayItem = trayItemForToplevel(toplevel)
        if (trayItem)
            return trayItem.icon

        return IconRegistry.source(IconRegistry.iconNameForToplevel(toplevel))
    }
}
