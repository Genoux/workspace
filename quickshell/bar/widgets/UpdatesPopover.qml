import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config
import qs.services as Services

// The dotfiles system at a glance: whether it is current, then version, health
// and backups. Every action hands off to the `dotfiles` engine; long ones open
// a terminal.
PopoverPanel {
    id: root

    signal collapseRequested()

    // The island sets its page width; the bar popover keeps its own.
    property int popoverWidth: StylePopover.updatesWidth

    readonly property var service: Services.Updates
    readonly property var status: service.status
    readonly property string version: status?.version ?? service.lastUpdate?.version ?? ""
    readonly property int textInset: fillInset + StylePopover.updatesCardPadding

    readonly property string headline: {
        if (service.checking)
            return "Checking for updates…"
        if (!service.check)
            return "Not checked yet"
        return service.updateAvailable ? "Update available" : "Up to date"
    }

    readonly property string detail: {
        if (!service.updateAvailable)
            return version ? `Version ${version}` : ""
        const parts = []
        if (service.releaseAvailable)
            parts.push(`${service.check.latest} is out`)
        if (service.packagesPending > 0)
            parts.push(`${service.packagesPending} package update${service.packagesPending === 1 ? "" : "s"}`)
        return parts.join(" · ")
    }

    readonly property var rows: {
        const failed = (status?.failed_units?.system ?? []).concat(status?.failed_units?.user ?? [])
        const list = [
            { label: "Last update", value: service.lastUpdate ? formatTime(service.lastUpdate.updated_at) : "Never" },
            { label: "Services", value: status ? (failed.length ? `${failed.length} failed: ${failed.join(", ")}` : "All running") : "…", alert: failed.length > 0 },
            { label: "Disk", value: status ? `${Math.floor(status.disk.root_free_bytes / 1073741824)} GiB free` : "…" },
            { label: "Backup", value: status ? (status.last_backup ? formatTime(status.last_backup) : "Never") : "…", alert: status !== null && !status.last_backup },
        ]
        if (service.lastUpdate?.warning)
            list.unshift({ label: "Warning", value: service.lastUpdate.warning, alert: true })
        return list
    }

    function formatTime(iso) {
        return Qt.formatDateTime(new Date(iso), "ddd d MMM, HH:mm")
    }

    onDisplayingChanged: {
        if (displaying)
            service.refreshStatus()
    }

    component UpdateAction: Button {
        Layout.fillWidth: true
        Layout.preferredHeight: StylePopover.updatesActionHeight
        radius: StylePopover.updatesActionRadius
        fontSize: StyleTokens.fontSizeSm
        foreground: active ? StyleControl.chipContent : Colors.base05
        background: StyleTokens.alphaLight
        hoverBackground: StyleTokens.alphaActive
        activeBackground: StyleControl.chipFill
        interactive: true
    }

    Item {
        implicitWidth: root.popoverWidth
        implicitHeight: content.implicitHeight + root.textInset
            - StylePopover.systemInfoRowPadding - (root.embedded ? StyleIsland.dockGap : 0)
        width: implicitWidth
        height: implicitHeight

        ColumnLayout {
            id: content

            width: parent.width
            spacing: 0

            PopoverHeader {
                Layout.fillWidth: true
                title: "Updates"
            }

            PopoverSeparator {
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.margins: root.fillInset
                Layout.bottomMargin: 0
                implicitHeight: card.implicitHeight + StylePopover.updatesCardPadding * 2
                radius: StylePopover.updatesCardRadius
                color: StyleIsland.cardFill

                ColumnLayout {
                    id: card

                    anchors.fill: parent
                    anchors.margins: StylePopover.updatesCardPadding
                    spacing: StyleTokens.space2

                    Text {
                        Layout.fillWidth: true
                        text: root.headline
                        color: Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeLg
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.detail
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeSm
                        wrapMode: Text.Wrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: StylePopover.updatesCardPadding - StyleTokens.space2
                        spacing: StylePopover.updatesActionGap

                        UpdateAction {
                            text: root.service.checking ? "Checking…" : (root.service.updateAvailable ? "Check again" : "Check for updates")
                            interactive: !root.service.checking
                            onClicked: root.service.checkNow()
                        }

                        UpdateAction {
                            visible: root.service.updateAvailable
                            active: true
                            text: "Update now"
                            onClicked: {
                                root.service.update()
                                root.collapseRequested()
                            }
                        }
                    }
                }
            }

            Repeater {
                model: root.rows

                RowLayout {
                    id: row

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.leftMargin: root.textInset
                    Layout.rightMargin: root.textInset
                    Layout.topMargin: (index === 0 ? StylePopover.systemInfoListGap : 0) + StylePopover.systemInfoRowPadding
                    Layout.bottomMargin: StylePopover.systemInfoRowPadding
                    spacing: StylePopover.systemInfoLabelGap

                    Text {
                        Layout.alignment: Qt.AlignTop
                        text: row.modelData.label
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeSm
                    }

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.value
                        color: row.modelData.alert ? Colors.base08 : Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeSm
                        horizontalAlignment: Text.AlignRight
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
