import QtQuick
import qs
import qs.components
import qs.config

Item {
    id: overview

    required property date checkedAt
    required property string sourceName
    required property int managed
    required property int changed
    required property var groups
    required property bool onlineAvailable
    required property bool localEdits
    required property bool busy
    required property bool comparing
    required property string onlineResult
    readonly property string onlineHint: {
        if (busy && comparing) return "Comparing saved and online copies"
        switch (onlineResult) {
        case "same": return "Your saved and online copies match"
        case "localEdits": return "Your saved copy has local edits"
        case "behind": return "Updates available online"
        case "ahead": return "Your saved copy is ahead"
        case "diverged": return "Both copies changed"
        case "different": return "Your online copy differs"
        case "offline": return "Couldn’t reach your online copy"
        }
        return localEdits ? "Your saved copy has local edits" : "Compare your saved and online copies"
    }
    readonly property bool different: changed > 0
    readonly property string appSummary: {
        const names = groups.filter(group => !different || group.changed > 0).map(group => group.name)
        if (!names.length)
            return "See settings by app"
        if (names.length < 3)
            return names.join(" and ")
        return names.slice(0, 2).join(", ") + " and " + (names.length - 2) + " more"
    }

    signal browse()
    signal check()
    signal configure()

    ChezmoiBanner {
        visible: overview.managed > 0 || overview.different
        x: actions.x
        width: actions.width
        anchors.top: parent.top
        anchors.topMargin: StyleIsland.fillPaddingTop
        anchors.bottom: actions.top
        anchors.bottomMargin: StyleIsland.dockGap
        checkedAt: overview.checkedAt
        managed: overview.managed
        changed: overview.changed
    }

    PanelStatus {
        visible: !overview.managed && !overview.different
        anchors.top: parent.top
        anchors.bottom: actions.top
        width: parent.width
        icon: IconRegistry.themeIcon("folder-symbolic")
        heading: "Nothing saved yet"
        detail: "Settings you track with Chezmoi will appear here."
    }

    SlidingHighlight {
        run: actions
    }

    Column {
        id: actions
        anchors.bottom: parent.bottom
        x: StyleIsland.fillInset
        width: parent.width - x * 2
        spacing: StylePopover.listRowSpacing

        IslandCommandRow {
            visible: overview.groups.length > 0
            enabled: !overview.busy
            icon: IconRegistry.themeIcon("view-list-symbolic")
            title: overview.different ? "Review changes" : "Browse settings"
            description: overview.appSummary
            onActivated: overview.browse()
        }

        IslandCommandRow {
            enabled: !overview.busy
            icon: IconRegistry.themeIcon(overview.onlineAvailable ? "system-search-symbolic" : "view-restore-symbolic")
            title: {
                if (overview.busy)
                    return overview.comparing ? "Checking online…" : "Checking this device…"
                return overview.onlineAvailable ? "Check online" : "Check again"
            }
            description: overview.onlineAvailable ? overview.onlineHint : "Recheck this device’s settings"
            onActivated: overview.check()
        }

        IslandCommandRow {
            enabled: !overview.busy
            icon: IconRegistry.themeIcon("chezmoi-symbolic")
            title: "Connection settings"
            description: overview.sourceName || "Change source or edit configuration"
            onActivated: overview.configure()
        }
    }
}
