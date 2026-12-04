import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config
import qs.services as Services

// The dotfiles system at a glance: version, pending updates, health. Every
// action hands off to the `dotfiles` engine; long ones open a terminal.
PopoverPanel {
    id: root

    signal collapseRequested()

    // The island sets its page width; the bar popover keeps its own.
    property int popoverWidth: StylePopover.updatesWidth

    readonly property var service: Services.Updates
    readonly property var status: service.status
    readonly property int textInset: fillInset + StylePopover.contentPaddingH

    readonly property string updatesText: {
        if (service.checking)
            return "Checking…"
        if (!service.check)
            return "Not checked yet"
        const parts = []
        if (service.releaseAvailable)
            parts.push(`${service.check.latest} available`)
        if (service.packagesPending > 0)
            parts.push(`${service.packagesPending} package update${service.packagesPending === 1 ? "" : "s"}`)
        return parts.length ? parts.join(", ") : "Up to date"
    }

    readonly property var rows: {
        const failed = (status?.failed_units?.system ?? []).concat(status?.failed_units?.user ?? [])
        const list = [
            { label: "Version", value: status?.version ?? service.lastUpdate?.version ?? "…" },
            { label: "Updates", value: updatesText },
            { label: "Last update", value: service.lastUpdate ? formatTime(service.lastUpdate.updated_at) : "Never" },
            { label: "Services", value: status ? (failed.length ? `${failed.length} failed: ${failed.join(", ")}` : "All running") : "…", alert: failed.length > 0 },
            { label: "Disk", value: status ? `${Math.floor(status.disk.root_free_bytes / 1073741824)} GiB free` : "…" },
            { label: "Backup", value: status ? (status.last_backup ? formatTime(status.last_backup) : "Never") : "…", alert: status !== null && !status.last_backup },
        ]
        if (service.lastUpdate?.warning)
            list.splice(3, 0, { label: "Warning", value: service.lastUpdate.warning, alert: true })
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
        implicitHeight: content.implicitHeight + root.fillInset
        width: implicitWidth
        height: implicitHeight

        ColumnLayout {
            id: content

            width: parent.width
            spacing: 0

            PopoverHeader {
                Layout.fillWidth: true
                title: "Updates"

                PillButton {
                    text: root.service.checking ? "Checking…" : "Check"
                    interactive: !root.service.checking
                    onClicked: root.service.checkNow()
                }
            }

            Repeater {
                model: root.rows

                RowLayout {
                    id: row

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.leftMargin: root.textInset
                    Layout.rightMargin: root.textInset
                    Layout.topMargin: StylePopover.systemInfoRowPadding
                    Layout.bottomMargin: StylePopover.systemInfoRowPadding
                    spacing: StylePopover.systemInfoLabelGap

                    Text {
                        Layout.preferredWidth: StylePopover.updatesLabelWidth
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
                        wrapMode: Text.Wrap
                    }
                }
            }

            PillButton {
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: StylePopover.systemInfoListGap
                Layout.rightMargin: root.textInset
                active: root.service.updateAvailable
                text: root.service.updateAvailable ? "Update now" : "Run update"
                onClicked: {
                    root.service.update()
                    root.collapseRequested()
                }
            }
        }
    }
}
