import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config
import qs.services as Services

PopoverPanel {
    id: root

    signal collapseRequested()

    // The island sets its page width; the bar popover keeps its own.
    property int popoverWidth: StylePopover.updatesWidth

    readonly property var service: Services.Updates
    readonly property var status: service.status
    readonly property string version: service.check?.current || status?.version || service.lastUpdate?.version || ""
    readonly property int textInset: StylePopover.contentPaddingH
    readonly property bool retry: service.updateError.length > 0
    readonly property string notes: service.releaseAvailable && !service.updating
        ? (service.check.release_notes || "").trim().replace(/^- (?:\w+)(?:\(([^)]+)\))?!?: (.+)$/gm,
            (_, scope, subject) => "• " + (scope ? scope + " · " : "") + subject)
        : ""

    readonly property string headline: {
        if (service.updating)
            return service.stage ? `Updating · Step ${service.stage[1]} of ${service.stage[2]}` : "Starting update…"
        if (service.checking)
            return "Checking for updates…"
        if (retry)
            return "Update stopped"
        if (service.checkFailed)
            return "Check failed"
        if (!service.check)
            return "Not checked yet"
        if (service.updateAvailable)
            return "Update available"
        return service.check.warning ? "Check incomplete" : "Up to date"
    }

    readonly property string detail: {
        if (service.updating)
            return service.stage?.[3] ?? service.step
        if (retry)
            return service.updateError
        if (!service.updateAvailable)
            return version ? `Version ${version}` : ""
        const parts = []
        if (service.releaseAvailable)
            parts.push(version ? `${version} → ${service.check.latest}` : service.check.latest)
        if (service.packagesPending > 0)
            parts.push(`${service.packagesPending} package update${service.packagesPending === 1 ? "" : "s"}`)
        return parts.join("\n")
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
        if (displaying) {
            service.refreshStatus()
            service.refreshProgress()
        }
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
                    visible: root.service.updateAvailable && !root.service.updating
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
                        color: root.retry ? Colors.base08 : root.service.updateAvailable ? Colors.base0D : Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Font.Medium
                        wrapMode: Text.Wrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.detail
                        textFormat: Text.PlainText
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        wrapMode: Text.Wrap
                    }
                }

                FilledButton {
                    visible: !root.service.updating
                    text: root.retry ? "Retry" : root.service.updateAvailable ? "Update" : "Check"
                    Accessible.name: root.retry ? "Retry update" : root.service.updateAvailable ? "Update now" : "Check for updates"
                    enabled: !root.service.busy
                    onClicked: {
                        if (!root.service.updateAvailable && !root.retry) {
                            root.service.checkNow()
                            return
                        }
                        root.service.update()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: root.textInset
                Layout.rightMargin: root.textInset
                Layout.bottomMargin: StyleTokens.space16
                visible: root.service.updating
                implicitHeight: StylePopover.forecastBarHeight
                radius: height / 2
                color: StyleTokens.alphaLight

                Rectangle {
                    height: parent.height
                    width: parent.width * root.service.progress
                    radius: parent.radius
                    color: Colors.base0D
                    Behavior on width { NumberAnimation { duration: 180 } }
                }
            }

            Text {
                Layout.leftMargin: root.textInset
                Layout.bottomMargin: StyleTokens.space6
                visible: root.notes.length > 0
                text: "What’s new"
                color: Colors.base07
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowTitleSize
                font.weight: Font.Medium
            }

            Flickable {
                id: notesView
                Layout.fillWidth: true
                Layout.leftMargin: root.textInset
                Layout.rightMargin: root.textInset
                Layout.bottomMargin: StyleTokens.space16
                Layout.preferredHeight: Math.min(contentHeight, StylePopover.listMaxHeight / 2)
                visible: root.notes.length > 0
                clip: true
                contentWidth: width
                contentHeight: changes.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Text {
                    id: changes
                    width: notesView.width - StyleTokens.space12
                    text: root.notes
                    onTextChanged: notesView.contentY = 0
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Colors.base05
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StylePopover.rowDetailSize
                    lineHeight: 1.25
                }

                Rectangle {
                    parent: notesView
                    visible: notesView.visibleArea.heightRatio < 1
                    anchors.right: parent.right
                    y: notesView.visibleArea.yPosition * parent.height
                    width: StyleTokens.space4
                    height: notesView.visibleArea.heightRatio * parent.height
                    radius: width / 2
                    color: Colors.base04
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
