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
    readonly property int textInset: StylePopover.contentPaddingH

    readonly property string headline: {
        if (service.checking)
            return "Checking for updates…"
        if (service.checkFailed)
            return "Check failed"
        if (!service.check)
            return "Not checked yet"
        if (service.updateAvailable)
            return "Update available"
        return service.check.warning ? "Check incomplete" : "Up to date"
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
        const placeholder = service.statusPlaceholder
        const units = status?.failed_units
        const failed = (units?.system ?? []).concat(units?.user ?? [])
        const services = failed.length ? `${failed.length} failed: ${failed.join(", ")}`
            : units?.system && units?.user ? "No failures" : placeholder
        const free = status?.disk?.root_free_bytes
        const backup = status?.last_backup
        const list = [
            { label: "Last update", value: service.lastUpdate ? formatTime(service.lastUpdate.updated_at) : "Never" },
            { label: "Services", value: services, alert: failed.length > 0 },
            { label: "Disk", value: Number.isFinite(free) ? `${Math.floor(free / 1073741824)} GiB free` : placeholder },
            { label: "Backup", value: backup === undefined ? placeholder : backup ? formatTime(backup) : "Never", alert: backup === null },
        ]
        if (service.lastUpdate?.warning)
            list.unshift({ label: "Warning", value: service.lastUpdate.warning, alert: true })
        if (service.check?.warning)
            list.unshift({ label: "Check", value: service.check.warning, alert: true })
        return list
    }

    function formatTime(iso) {
        return Qt.formatDateTime(new Date(iso), "ddd d MMM, HH:mm")
    }

    onDisplayingChanged: {
        if (displaying)
            service.refreshStatus()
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
                FilledButton {
                    visible: root.service.updateAvailable
                    enabled: !root.service.checking
                    text: "Check again"
                    onClicked: root.service.checkNow()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.textInset
                Layout.rightMargin: root.textInset
                Layout.topMargin: StyleTokens.space20
                Layout.bottomMargin: StyleTokens.space16
                spacing: StyleTokens.space12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: StyleTokens.space4

                    Text {
                        Layout.fillWidth: true
                        text: root.headline
                        color: root.service.updateAvailable ? Colors.base0D : Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.detail
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        wrapMode: Text.Wrap
                    }
                }

                FilledButton {
                    text: root.service.updateAvailable ? "Update" : "Check"
                    Accessible.name: root.service.updateAvailable ? "Update now" : "Check for updates"
                    enabled: !root.service.checking
                    onClicked: {
                        if (!root.service.updateAvailable) {
                            root.service.checkNow()
                            return
                        }
                        root.service.update()
                        root.collapseRequested()
                    }
                }
            }

            PopoverSeparator {
                Layout.fillWidth: true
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
                        font.pixelSize: StylePopover.rowDetailSize
                    }

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.value
                        color: row.modelData.alert ? Colors.base08 : Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        horizontalAlignment: Text.AlignRight
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
