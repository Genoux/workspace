pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtCore
import QtQuick

Singleton {
    readonly property var tuiExecutables: ["btop", "impala", "fastfetch", "battop"]
    readonly property var localScripts: ["launch-or-focus", "system-screenrecord", "system-screenshot", "system-update"]
    readonly property string homePath: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "")
    readonly property string dotfilesBin: homePath + "/.local/share/dotfiles/bin/"
    readonly property string stateDir: homePath + "/.local/state/quickshell"

    function normalize(value) {
        return String(value || "").toLowerCase().trim()
    }

    function commandArgs(command) {
        return Array.isArray(command) ? command : String(command).split(/\s+/).filter(Boolean)
    }

    function termMatchesField(term, field) {
        if (!term || term.length < 2 || !field || field.length < 2)
            return false
        return field.includes(term) || term.includes(field)
    }

    function toplevelClass(toplevel) {
        return normalize(toplevel.wayland?.appId || toplevel.lastIpcObject?.class || toplevel.lastIpcObject?.initialClass)
    }

    function findToplevel(appId, fallback) {
        const needles = [appId, fallback].map(normalize).filter(term => term.length > 2)
        if (!needles.length)
            return null

        return Hyprland.toplevels.values.find(toplevel => {
            const cls = toplevelClass(toplevel)
            const title = normalize(toplevel.title)
            return needles.some(needle => termMatchesField(needle, cls) || termMatchesField(needle, title))
        }) ?? null
    }

    // Exact, unlike findToplevel: a notification's app name is free text, and
    // matched against window titles it raised whatever window mentioned it.
    function findToplevelByClass(className) {
        const wanted = normalize(className)
        if (!wanted)
            return null

        return Hyprland.toplevels.values.find(toplevel => toplevelClass(toplevel) === wanted) ?? null
    }

    function runLocalScript(scriptName, extraArgs) {
        const parts = [dotfilesBin + scriptName].concat(extraArgs ?? [])
        const command = parts.join(" ")
        console.log(`ShellActions local script: ${command}`)
        Quickshell.execDetached([
            "hyprctl",
            "dispatch",
            `function() hl.dispatch(hl.dsp.exec_cmd(${quoteLuaString(command)})) end`,
        ])
    }

    function run(command) {
        const args = commandArgs(command)
        if (!args.length)
            return

        const executable = String(args[0])
        if (!executable.includes("/") && localScripts.includes(executable)) {
            runLocalScript(executable, args.slice(1))
            return
        }

        Quickshell.execDetached(args)
    }

    function switchKeyboardLayout(device) {
        const target = device && String(device).length > 0 ? String(device) : "current"
        Quickshell.execDetached(["hyprctl", "switchxkblayout", target, "next"])
    }

    function dispatchLua(expression) {
        Hyprland.dispatch(expression)
    }

    function focusWindow(selector) {
        dispatchLua(`function() hl.dsp.focus({ window = ${quoteLuaString(selector)} }) end`)
    }

    function switchWorkspace(workspace) {
        const id = typeof workspace === "object" ? workspace?.id : Number(workspace)
        if (!Number.isFinite(id))
            return

        dispatchLua(`function() require("actions.workspaces").switch(${id}) end`)
    }

    function launchOrFocus(appId, command, fallback) {
        const className = fallback || appId
        const args = commandArgs(command)
        const executable = args[0] || className

        if (tuiExecutables.includes(executable) || tuiExecutables.includes(normalize(appId))) {
            const extraArgs = args.slice(1)
            let expression = `function() require("actions.launchers").launchOrFocus(${quoteLuaString(appId)}, ${quoteLuaString(executable)}, ${quoteLuaString(className)}`
            for (const extra of extraArgs)
                expression += `, ${quoteLuaString(extra)}`
            expression += ") end"
            dispatchLua(expression)
            return
        }

        const match = findToplevel(appId, className)
        if (match?.wayland) {
            match.wayland.activate()
            return
        }

        run(args)
    }

    function focusedScreen() {
        const monitor = Hyprland.focusedMonitor
        if (!monitor)
            return Quickshell.screens[0] ?? null

        return Quickshell.screens.find((candidate) => {
            const hyprMonitor = Hyprland.monitorFor(candidate)
            return hyprMonitor === monitor || hyprMonitor?.name === monitor?.name
        }) ?? Quickshell.screens[0] ?? null
    }

    function quoteLuaString(value) {
        return `"${String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`
    }
}
