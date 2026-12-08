pragma Singleton

import Quickshell
import Quickshell.Io
import QtQml
import qs.config

Singleton {
    id: root

    readonly property string historyPath: `${ShellActions.stateDir}/launcher-history.json`
    readonly property int maxEntries: 200

    // Launch order, most recent first. Authoritative in memory: the file backs
    // it up, it is not re-read and re-parsed on every lookup.
    property var recentIds: []

    // id -> launch rank. Rebuilt only when the history changes, because the
    // search comparator reaches for it O(n log n) times per keystroke.
    readonly property var recentRanks: {
        const ranks = new Map()
        recentIds.forEach((entryId, index) => ranks.set(entryId, index))
        return ranks
    }

    // id -> { entry, name, haystack }. Rebuilt once per scan of the installed
    // entries; joining and lowercasing every desktop entry per keystroke was the
    // second-largest cost in the filter, and rebuilding on every change of the
    // list ran ten times per rescan (IconRegistry.installedApps). A rescan
    // deletes the DesktopEntry objects it replaced, so a cached array of them
    // left unrefreshed is a segfault the next time a delegate writes modelData:
    // applicationsChanged comes after the replacement and before those deletes
    // (core/desktopentry.cpp onScanCompleted), so the index never holds one.
    property var searchIndex: new Map()

    function indexInstalledEntries() {
        searchIndex = new Map(DesktopEntries.applications.values.map((entry) => [entry.id, {
            entry: entry,
            name: String(entry.name ?? "").toLowerCase(),
            haystack: [
                entry.name,
                entry.genericName,
                entry.comment,
                entry.id,
                ...(entry.keywords ?? []),
                ...(entry.categories ?? []),
            ].join(" ").toLowerCase()
        }]))
    }

    function desktopId(entryId) {
        const text = String(entryId ?? "").trim()
        if (!text)
            return ""

        return text.endsWith(".desktop") ? text.slice(0, -".desktop".length) : text
    }

    function parseRecent(text) {
        try {
            const data = JSON.parse(String(text || "{}"))
            const seen = new Set()
            const recent = []

            if (Array.isArray(data.recent)) {
                for (const entryId of data.recent) {
                    const id = desktopId(entryId)
                    if (!id || seen.has(id))
                        continue

                    seen.add(id)
                    recent.push(id)
                }
            }

            return recent
        } catch (error) {
            return []
        }
    }

    function recentEntries() {
        return recentIds
            // An uninstalled app lingers in history and has no index entry.
            .map((entryId) => searchIndex.get(entryId)?.entry)
            .filter((entry) => !!entry)
    }

    // Tier ahead of recency: an app whose NAME opens with the query outranks
    // one that merely mentions it in a category, however recently that one ran.
    // Matching still spans the whole haystack, only the ordering is tiered.
    function matchTier(indexed, terms, normalizedQuery) {
        if (!terms.every((term) => indexed.haystack.includes(term)))
            return -1

        if (indexed.name.startsWith(normalizedQuery))
            return 0
        if (indexed.name.includes(normalizedQuery))
            return 1
        return 2
    }

    function search(normalizedQuery, limit) {
        const terms = normalizedQuery.split(/\s+/).filter((term) => term.length > 0)
        if (terms.length === 0) {
            const recent = recentEntries()
            if (recent.length > 0)
                return recent
            // A fresh install has no history yet: the apps by name, not "No Results".
            return Array.from(searchIndex.values())
                .sort((left, right) => left.name.localeCompare(right.name))
                .slice(0, limit)
                .map((indexed) => indexed.entry)
        }

        return Array.from(searchIndex.values())
            .map((indexed) => ({
                indexed: indexed,
                tier: matchTier(indexed, terms, normalizedQuery),
                rank: recentRanks.get(indexed.entry.id) ?? Number.MAX_SAFE_INTEGER
            }))
            .filter((match) => match.tier >= 0)
            .sort((left, right) => {
                if (left.tier !== right.tier)
                    return left.tier - right.tier
                if (left.rank !== right.rank)
                    return left.rank - right.rank
                return left.indexed.name.localeCompare(right.indexed.name)
            })
            .slice(0, limit)
            .map((match) => match.indexed.entry)
    }

    function syncFromFile() {
        recentIds = historyFile.loaded ? parseRecent(historyFile.text()) : []
    }

    function record(entry) {
        const id = desktopId(entry?.id)
        if (!id)
            return

        recentIds = [id, ...recentIds.filter((existingId) => existingId !== id)].slice(0, maxEntries)
        if (!historyFile.adapter)
            return

        historyFile.adapter.recent = recentIds
        historyFile.writeAdapter()
    }

    Process {
        id: ensureDir

        command: ["mkdir", "-p", ShellActions.stateDir]
        running: true
    }

    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root.indexInstalledEntries()
        }
    }

    Component.onCompleted: indexInstalledEntries()

    FileView {
        id: historyFile

        path: root.historyPath
        printErrors: false

        onLoadedChanged: root.syncFromFile()

        JsonAdapter {
            property list<string> recent: []
        }
    }
}
