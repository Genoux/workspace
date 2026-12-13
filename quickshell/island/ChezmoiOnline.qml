import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config

ColumnLayout {
    id: online

    required property var snapshot
    required property bool busy
    readonly property string result: snapshot?.online ?? ""
    readonly property bool reviewable: result === "behind" || result === "different"
    signal retry()
    signal review()

    spacing: 0

    PanelStatus {
        Layout.fillWidth: true
        Layout.fillHeight: true
        icon: IconRegistry.themeIcon(online.result === "same" ? "emblem-ok-symbolic"
            : online.result === "offline" ? "network-wireless-offline-symbolic" : "chezmoi-symbolic")
        accent: online.result === "same" ? Colors.base0B : Colors.base0A
        heading: {
            switch (online.result) {
            case "same": return "Your copies match"
            case "localEdits": return "Local edits in your saved copy"
            case "behind": return "Updates available online"
            case "ahead": return "Your saved copy is ahead"
            case "diverged": return "Both copies have changed"
            case "different": return "Your copies differ"
            default: return "Online copy unavailable"
            }
        }
        detail: {
            switch (online.result) {
            case "same": return online.snapshot?.changed
                ? "Your saved copy matches online. This device still has changes to review."
                : "Your saved settings match the online copy."
            case "localEdits": return "Your edits haven’t been shared. Nothing was uploaded."
            case "ahead": return "You have local commits that aren’t online. Share them from your Git app when ready."
            case "diverged": return "Review both histories in your Git app before updating. Neither copy was changed."
            case "behind":
            case "different":
                if (online.snapshot?.localEdits)
                    return "Your saved copy also has local edits. Review the differences before deciding what to keep."
                return "Review the online history first. Updating your saved copy and applying it to this device are separate steps."
            default: return "Check your connection and account access, then try again."
            }
        }
    }

    FilledButton {
        Layout.fillWidth: true
        Layout.leftMargin: StyleIsland.fillInset
        Layout.rightMargin: StyleIsland.fillInset
        minimumHeight: StylePopover.rowHeight
        visible: online.result === "offline" || online.reviewable
        enabled: !online.busy
        text: online.busy ? "Checking…" : online.reviewable ? "Review in terminal" : "Try again"
        onClicked: online.reviewable ? online.review() : online.retry()
    }
}
