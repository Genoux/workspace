import QtQuick
import qs
import qs.components
import qs.config

Item {
    id: connection

    required property var snapshot
    required property bool inspectOnly
    signal changeRequested()
    signal folderRequested()
    signal editRequested()

    IslandStatus {
        x: StylePopover.contentPaddingH
        width: parent.width - x * 2
        height: actions.y
        icon: IconRegistry.themeIcon("chezmoi-symbolic")
        iconSize: StylePopover.tileIconSize
        accent: Colors.base0D
        title: connection.snapshot?.sourceName || "Chezmoi"
        detail: {
            if (connection.snapshot?.state !== "ready")
                return "Check your configuration"
            switch (connection.snapshot?.remote) {
            case "default": return "Connected · Default online branch"
            case "tracked": return "Connected · Tracked online branch"
            default: return "Local folder · No online comparison"
            }
        }
    }

    SlidingHighlight { run: actions }

    Column {
        id: actions
        anchors.bottom: parent.bottom
        x: StyleIsland.fillInset
        width: parent.width - x * 2
        spacing: StylePopover.listRowSpacing

        IslandCommandRow {
            title: "Change source"
            description: "Use GitHub, a link or a local folder"
            icon: IconRegistry.themeIcon("view-restore-symbolic")
            onActivated: connection.changeRequested()
        }

        IslandCommandRow {
            title: "Open saved settings"
            description: "Browse in your file manager"
            icon: IconRegistry.themeIcon("folder-symbolic")
            enabled: !connection.inspectOnly
            onActivated: connection.folderRequested()
        }

        IslandCommandRow {
            title: "Edit configuration"
            description: "Open Chezmoi’s editor in a terminal"
            icon: IconRegistry.themeIcon("utilities-terminal-symbolic")
            enabled: !connection.inspectOnly
            onActivated: connection.editRequested()
        }
    }
}
