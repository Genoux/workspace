import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs
import qs.components
import qs.config
import qs.services

PopoverPanel {
    id: root

    flushBottom: true

    property int popoverWidth: StylePopover.systemInfoWidth
    // Inside each card, text starts where the hero's does: one left edge from
    // the hostname down to the last value.
    readonly property int cardPadding: StyleIsland.heroPadding
    readonly property string operatingSystem: SystemInfo.software.find(row => row.label === "OS")?.value ?? ""
    // Memory and storage are the two figures worth reading at a glance, so
    // they stand as bars above the list instead of as rows in it.
    readonly property var usageLabels: ["Memory", "Storage"]
    readonly property var usage: usageLabels
        .map(label => SystemInfo.hardware.find(row => row.label === label))
        .filter(Boolean)
        .map(row => ({
            label: row.label,
            percent: Number((row.value.match(/\((\d+)%\)/) ?? [])[1] ?? 0),
            accent: row.label === "Memory" ? Colors.base0E : Colors.base0B,
            // "21.53 GiB / 30.50 GiB (71%)" reads "21.5 / 30.5 GiB".
            detail: row.value.replace(/\s*\(\d+%\)\s*$/, "")
                .replace(/^([\d.]+) (\w+) \/ ([\d.]+) \2$/, (whole, used, unit, total) =>
                    `${Number(used).toFixed(1)} / ${Number(total).toFixed(1)} ${unit}`)
        }))
    // Each monitor from Hyprland, live: its name and diagonal, then its mode
    // at the refresh rate it is running now. `values` is a QML list, and this
    // engine has no flatMap, so the pairs are concatenated by hand.
    readonly property var displays: Array.from(Hyprland.monitors.values).reduce((rows, monitor) => {
        const info = monitor.lastIpcObject ?? {}
        const inches = Math.round(Math.hypot(info.physicalWidth ?? 0, info.physicalHeight ?? 0) / 25.4)
        const name = [String(info.make ?? "").split(" ")[0], info.model || monitor.name].filter(Boolean).join(" ")
        return rows.concat([
            { label: "Display", value: [name, inches > 0 ? `${inches}"` : ""].filter(Boolean).join(" · ") },
            { label: "Display", value: `${info.width ?? monitor.width}×${info.height ?? monitor.height} · ${Math.round(info.refreshRate ?? 0)} Hz` }
        ])
    }, [])
    // Two cards of rows; the hero already names the OS and the uptime.
    readonly property var groups: [
        SystemInfo.hardware.filter(row => !usageLabels.includes(row.label) && row.label !== "Display").concat(displays),
        SystemInfo.software.filter(row => row.label !== "OS")
    ]

    // Monitor details are read when asked for, not pushed, so a refresh rate
    // changed since the last look shows on the next open.
    onActiveChanged: {
        if (active)
            Hyprland.refreshMonitors()
    }

    Item {
        implicitWidth: root.popoverWidth
        implicitHeight: content.implicitHeight + root.fillInset + (root.embedded ? StyleIsland.pagePaddingBottom : root.fillInset)
        width: implicitWidth
        height: implicitHeight

        ColumnLayout {
            id: content

            x: root.fillInset
            y: root.fillInset
            width: parent.width - root.fillInset * 2
            spacing: root.fillInset

            WallpaperCard {
                shown: root.displaying
                Layout.fillWidth: true
                Layout.preferredHeight: StylePopover.systemInfoHeroHeight

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: StyleIsland.heroPadding
                    spacing: StyleTokens.space2

                    Text {
                        width: parent.width
                        text: SystemInfo.hostname || "Reading system…"
                        color: Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeXl
                        font.weight: Font.Light
                        font.letterSpacing: StyleIsland.clockLetterSpacing
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: [root.operatingSystem, SystemInfo.uptime ? `up ${SystemInfo.uptime}` : ""].filter(Boolean).join(" · ")
                        color: Colors.base07
                        opacity: StyleIsland.heroDateOpacity
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        elide: Text.ElideRight
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: root.cardPadding
                Layout.rightMargin: root.cardPadding
                visible: SystemInfo.error.length > 0
                text: SystemInfo.error
                color: Colors.base08
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
                wrapMode: Text.Wrap
            }

            // The System page's meters: read-only, so nothing here looks like
            // a slider to drag.
            FillCard {
                Layout.fillWidth: true
                padding: root.cardPadding
                visible: root.usage.length > 0

                Row {
                    Layout.fillWidth: true
                    spacing: root.cardPadding * 2

                    Repeater {
                        model: root.usage

                        UsageMeter {
                            required property var modelData

                            width: (parent.width - parent.spacing * (root.usage.length - 1)) / root.usage.length
                            label: modelData.label
                            value: modelData.percent
                            detail: modelData.detail
                            accent: modelData.accent
                        }
                    }
                }
            }

            Repeater {
                model: root.groups

                FillCard {
                    id: group

                    required property var modelData

                    Layout.fillWidth: true
                    padding: root.cardPadding
                    visible: modelData.length > 0

                    Repeater {
                        model: group.modelData

                        RowLayout {
                            id: row

                            required property var modelData
                            required property int index
                            // A second GPU reads as a continuation of the first,
                            // not as a second "Graphics" heading.
                            readonly property bool continues: index > 0
                                && group.modelData[index - 1].label === modelData.label

                            Layout.fillWidth: true
                            Layout.topMargin: index === 0 ? 0 : StylePopover.systemInfoRowPadding
                            spacing: StylePopover.systemInfoLabelGap

                            Text {
                                Layout.preferredWidth: StylePopover.systemInfoLabelWidth
                                Layout.alignment: Qt.AlignTop
                                text: row.continues ? "" : row.modelData.label
                                color: Colors.base04
                                font.family: StyleTokens.fontSans
                                font.pixelSize: StylePopover.rowDetailSize
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.value
                                color: Colors.base05
                                font.family: StyleTokens.fontSans
                                font.pixelSize: StylePopover.rowDetailSize
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
        }
    }
}
