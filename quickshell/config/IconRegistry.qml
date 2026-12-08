pragma Singleton

import Quickshell
import QtQml
import QtQuick
import Qt.labs.folderlistmodel

Singleton {
    id: root

    // DesktopEntries.applications only populates once something binds it as a
    // model; without this every lookup below sees an empty list
    readonly property Instantiator desktopEntries: Instantiator {
        model: DesktopEntries.applications
        delegate: QtObject {}
    }

    // The installed applications as plain data, replaced only when a scan
    // changes them. Quickshell 0.3.2 rescans on any change beside the
    // application folders (it watches ~/.local/share itself), and each rescan
    // replaces every entry a user file shadows and signals the list once per
    // row (core/desktopentry.cpp onScanCompleted, core/model.hpp diffUpdate):
    // icon bindings that read the live list re-ran a dozen times per rescan.
    property var installedApps: []
    // Bumped after every scan. A lookup that has to read a live entry reads
    // this too: a scan rewrites an entry in place before replacing it, so its
    // reader would otherwise keep what it saw mid-scan.
    property int scanRevision: 0

    function snapshotInstalledApps() {
        const apps = DesktopEntries.applications.values
            .filter((entry) => entry.icon)
            .map((entry) => ({
                id: entry.id,
                idKey: entry.id.toLowerCase(),
                classKey: String(entry.startupClass ?? "").toLowerCase(),
                webAppKeys: webAppKeys(entry.execString),
                icon: entry.icon
            }))
            // The list's own order shifts between scans, as replaced entries
            // are reinserted; the comparison below must see only real changes.
            .sort((left, right) => left.id < right.id ? -1 : left.id > right.id ? 1 : 0)
        if (JSON.stringify(apps) !== JSON.stringify(installedApps))
            installedApps = apps
        scanRevision++
    }

    // A Chromium web app (--app=<url>) is known by its URL's host or path.
    function webAppKeys(execString) {
        const match = String(execString ?? "").match(/--app=(\S+)/)
        if (!match)
            return []

        try {
            const url = new URL(match[1])
            return [
                url.hostname.replace(/^www\./, ""),
                url.pathname.replace(/^\/+|\/+$/g, "").replace(/\//g, "_"),
            ]
                .map((key) => key.toLowerCase())
                .filter((key) => key.length > 0)
        } catch (_) {
            return []
        }
    }

    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root.snapshotInstalledApps()
        }
    }

    Component.onCompleted: snapshotInstalledApps()

    // First-party shell symbols are the shell's own set (assets/icons, Fluent
    // Regular), named after the freedesktop icons they replace; a name the set
    // does not draw yet falls back to the MacTahoe theme. Application and tray
    // icons remain application-owned.
    readonly property FolderListModel ownIconFiles: FolderListModel {
        folder: Qt.resolvedUrl("../assets/icons")
        nameFilters: ["*-symbolic.svg"]
        showDirs: false
    }

    // The Filled twin of each glyph, for the dock.
    readonly property FolderListModel filledIconFiles: FolderListModel {
        folder: Qt.resolvedUrl("../assets/icons/filled")
        nameFilters: ["*-symbolic.svg"]
        showDirs: false
    }

    readonly property var ownIcons: iconsByName(ownIconFiles)
    readonly property var filledIcons: iconsByName(filledIconFiles)

    function iconsByName(files) {
        return Array.from({ length: files.count }, (_, index) => index)
            .reduce((icons, index) => Object.assign(icons, {
                [files.get(index, "fileBaseName")]: files.get(index, "fileUrl").toString()
            }), {})
    }

    function themeIcon(name) {
        return ownIcons[name] ?? Quickshell.iconPath(name, "image-missing")
    }

    // The Filled twin of a source this registry resolved; anything without one,
    // a theme fallback or an app's artwork, comes back unchanged.
    function filled(source) {
        const name = String(source ?? "").split("/").pop().replace(/\.svg$/, "")
        return filledIcons[name] ?? source
    }

    readonly property var barControlIcons: ({
        bluetooth: "bluetooth-active-symbolic",
        components: "view-grid-symbolic",
        dotfiles: "utilities-terminal-symbolic",
        info: "emblem-favorite-symbolic",
        launcher: "system-search-symbolic",
        power: "system-shutdown-symbolic",
        camera: "camera-video-symbolic",
        microphone: "audio-input-microphone-symbolic",
        display: "video-display-symbolic",
        recording: "media-record-symbolic",
    })

    function barControlIcon(name) {
        const icon = barControlIcons[name]
        return icon ? themeIcon(icon) : ""
    }

    readonly property var captureIcons: ({
        "idle": "gnome-photos-symbolic",
        "shot-region": "crop-symbolic",
        "shot-window": "window-symbolic",
        "shot-screen": "video-display-symbolic",
        "record-region": "media-record-symbolic",
        "record-screen": "camera-video-symbolic",
        "audio-on": "audio-input-microphone-symbolic",
        "audio-off": "audio-input-microphone-muted-symbolic",
        "delay": "tools-timer-symbolic",
        "folder": "folder-symbolic",
        "copy": "edit-copy-symbolic",
        "copied": "emblem-ok-symbolic",
        "view": "view-reveal-symbolic",
        "edit": "edit-select-invert-symbolic",
        "play": "media-playback-start-symbolic",
        "discard": "user-trash-symbolic",
        "pause": "media-playback-pause-symbolic",
        "resume": "media-playback-start-symbolic",
        "stop": "media-playback-stop-symbolic",
    })

    function captureIcon(name) {
        const icon = captureIcons[name]
        return icon ? themeIcon(icon) : ""
    }

    function mediaIcon(name) {
        const icons = {
            "skip-backward": "media-skip-backward-symbolic",
            "play": "media-playback-start-symbolic",
            "pause": "media-playback-pause-symbolic",
            "skip-forward": "media-skip-forward-symbolic",
        }
        return themeIcon(icons[name] ?? "media-playback-stop-symbolic")
    }

    function shellIcon(name) {
        const icons = {
            "chevron-left": "go-previous-symbolic",
            "chevron-right": "go-next-symbolic",
            "navigation": "find-location-symbolic",
            "wallpaper": "preferences-desktop-wallpaper-symbolic",
        }
        return themeIcon(icons[name] ?? name)
    }

    // The freedesktop names come in steps of ten, each with a charging twin.
    function batteryIcon(percent, charging) {
        const level = Math.max(0, Math.min(100, Math.round(percent / 10) * 10))
        return themeIcon(`battery-level-${level}${charging ? "-charging" : ""}-symbolic`)
    }

    function volumeIcon(level, isMuted, hasSink) {
        if (!hasSink || isMuted)
            return themeIcon("audio-volume-muted-symbolic")
        if (level > 0.66)
            return themeIcon("audio-volume-high-symbolic")
        if (level > 0.33)
            return themeIcon("audio-volume-medium-symbolic")
        return themeIcon("audio-volume-low-symbolic")
    }

    function temperatureIcon(status) {
        return themeIcon("temperature-symbolic")
    }

    // Use the theme's dedicated weather family so the bar, header, and forecast
    // rows share the same small-size optical treatment.
    function weatherIcon(condition) {
        const icons = {
            "clear": "weather-clear-symbolic",
            "clear-night": "weather-clear-night-symbolic",
            "few-clouds": "weather-few-clouds-symbolic",
            "few-clouds-night": "weather-few-clouds-night-symbolic",
            "fog": "weather-fog-symbolic",
            "overcast": "weather-overcast-symbolic",
            "showers-scattered": "weather-showers-scattered-symbolic",
            "showers": "weather-showers-symbolic",
            "snow": "weather-snow-symbolic",
            "storm": "weather-storm-symbolic",
            "windy": "weather-windy-symbolic",
        }
        return themeIcon(icons[condition] ?? "weather-overcast-symbolic")
    }

    function weatherEmoji(condition) {
        const emoji = {
            "clear": "☀️",
            "clear-night": "🌙",
            "few-clouds": "⛅",
            "few-clouds-night": "☁️",
            "fog": "🌫️",
            "overcast": "☁️",
            "showers-scattered": "🌦️",
            "showers": "🌧️",
            "snow": "❄️",
            "storm": "⛈️",
            "windy": "💨",
        }
        return emoji[condition] ?? "☁️"
    }

    function bluetoothIcon(enabled) {
        return themeIcon("bluetooth-active-symbolic")
    }

    function networkIcon(name) {
        const icons = {
            "wireless": "network-wireless-signal-excellent-symbolic",
            "wireless-offline": "network-wireless-offline-symbolic",
            // A Wi-Fi fan is now the universal shorthand for internet access;
            // using it for Ethernet keeps the bar cleaner than a topology icon.
            "wired": "network-wireless-signal-excellent-symbolic",
            "wired-offline": "network-wireless-offline-symbolic",
            // The panel's cable row names the medium itself, so it shows one.
            "ethernet": "network-wired-symbolic",
            "offline": "network-wireless-offline-symbolic",
        }
        return themeIcon(icons[name] ?? "network-wireless-offline-symbolic")
    }

    function source(iconName) {
        return themeIcon(symbolicAliases[iconName] ?? iconName)
    }

    readonly property var symbolicAliases: ({
        "mic-on": "audio-input-microphone-symbolic",
        "monitor-video": "video-display-symbolic",
        "camera-video": "camera-video-symbolic",
    })

    // TUIs run in Ghostty as "tui.<app>", because Ghostty rejects a class that
    // is not a dotted GTK application id; the bare name is what owns the icon.
    function className(toplevel) {
        return rawClassName(toplevel).replace(/^tui\./, "")
    }

    function rawClassName(toplevel) {
        if (!toplevel)
            return ""

        const wayland = toplevel.wayland
        if (wayland && wayland.appId)
            return wayland.appId

        const ipc = toplevel.lastIpcObject
        if (ipc && ipc.class)
            return ipc.class

        if (ipc && ipc.initialClass)
            return ipc.initialClass

        return ""
    }

    // The app that names this exactly, with no fuzzy matching. An app's own
    // StartupWMClass outranks an entry that merely shares the name as its file
    // name: "orca" is both the Orca app's declared class and the id of GNOME's
    // Orca screen reader.
    function namedApp(name) {
        const normalized = String(name ?? "").trim().toLowerCase()
        if (!normalized)
            return null

        return installedApps.find((app) => app.classKey === normalized)
            ?? installedApps.find((app) => app.idKey === normalized)
            ?? null
    }

    // Entries the list leaves out (NoDisplay) are reachable only by name. An
    // empty name would match every entry without a StartupWMClass.
    function unlistedEntry(name) {
        const trimmed = String(name ?? "").trim()
        return trimmed ? DesktopEntries.heuristicLookup(trimmed) : null
    }

    function namedAppIcon(name) {
        const app = namedApp(name)
        if (app)
            return app.icon

        void root.scanRevision
        return unlistedEntry(name)?.icon ?? ""
    }

    // The live entry behind namedAppIcon, for a handler that raises or launches
    // it. Bindings use namedAppIcon.
    function declaredEntry(name) {
        const app = namedApp(name)
        const entry = app ? DesktopEntries.byId(app.id) : unlistedEntry(name)
        return entry?.icon ? entry : null
    }

    // Exact names first, then a class that contains an app's StartupWMClass or
    // the host or path of a web app's URL.
    function classAppIcon(className) {
        const normalized = String(className ?? "").trim().toLowerCase()
        if (!normalized)
            return ""

        return namedAppIcon(className)
            || installedApps.find((app) => (app.classKey && normalized.includes(app.classKey))
                || app.webAppKeys.some((key) => normalized.includes(key)))?.icon
            || ""
    }

    // A playback stream names the application that owns it but carries no icon,
    // so resolve it through the same desktop-entry lookup a window class uses.
    // Candidates run binary first: it is the stable identifier ("spotify"), while
    // application.name is display text that can be translated or decorated.
    function streamIcon(properties) {
        const props = properties ?? ({})

        const declared = String(props["application.icon_name"] ?? "").trim()
        if (declared.length > 0) {
            const themed = Quickshell.iconPath(declared, true)
            if (String(themed).length > 0)
                return themed
        }

        const candidates = [
            props["application.process.binary"],
            props["application.name"],
            props["node.name"],
        ]

        // Nothing identified it, but it is still audibly playing — say that much.
        return appIcon(candidates) || volumeIcon(1, false, true)
    }

    // A media player names its app by desktop entry and by display name.
    function playerIcon(player) {
        return appIcon([player?.desktopEntry, player?.identity]) || themeIcon("audio-x-generic-symbolic")
    }

    // The icon of the first candidate that names an installed application.
    function appIcon(candidates) {
        for (const candidate of candidates) {
            const icon = classAppIcon(candidate)
            if (icon) {
                const resolved = Quickshell.iconPath(icon, true)
                if (String(resolved).length > 0)
                    return resolved
            }
        }
        return ""
    }

    function iconNameForToplevel(toplevel) {
        const appClass = className(toplevel)
        return classAppIcon(appClass) || appClass || "application-x-executable"
    }
}
