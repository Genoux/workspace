import QtQuick
import qs
import qs.components
import qs.config
import qs.services

PopoverPanel {
    id: root

    flushBottom: true
    underFooter: showDevices

    readonly property int popoverWidth: StylePopover.panelWidth
    readonly property bool showDevices: BluetoothState.enabled && !BluetoothState.blocked && !BluetoothState.powerPending

    onActiveChanged: {
        if (!active)
            BluetoothState.stopScan()
    }

    Component.onDestruction: {
        if (active && !embedded)
            BluetoothState.stopScan()
    }

    Item {
        implicitWidth: root.popoverWidth
        implicitHeight: content.implicitHeight
        width: implicitWidth
        height: implicitHeight

        Column {
            id: content

            width: parent.width
            spacing: 0

            PopoverHeader {
                width: parent.width
                title: "Bluetooth"

                Toggle {
                    Accessible.name: "Bluetooth"
                    checked: BluetoothState.enabled
                    interactive: BluetoothState.available && !BluetoothState.blocked && !BluetoothState.powerPending
                    onToggled: BluetoothState.toggleAdapter()
                }
            }

            PopoverMessage {
                visible: !root.showDevices || !!BluetoothState.powerError
                width: parent.width
                height: root.showDevices ? StylePopover.rowHeight : StylePopover.emptyStateHeight
                text: {
                    if (!BluetoothState.available)
                        return "No Bluetooth adapter"
                    if (BluetoothState.blocked)
                        return "Bluetooth is blocked"
                    if (BluetoothState.powerPending)
                        return BluetoothState.requestedAdapterEnabled ? "Turning on Bluetooth…" : "Turning off Bluetooth…"
                    return BluetoothState.powerError || "Bluetooth is off"
                }
            }

            // Scrolls as one list so the section eyebrows travel with their
            // rows; the panel keeps a fixed header above it.
            PanelFlickable {
                id: deviceList
                underDock: root.embedded && root.underFooter

                visible: root.showDevices
                width: parent.width
                height: visible ? root.listViewportHeight(deviceColumn) : 0
                contentHeight: deviceColumn.implicitHeight

                SlidingHighlight {
                    run: deviceColumn
                }

                Column {
                    id: deviceColumn

                    width: deviceList.width
                    topPadding: root.listStartPadding
                    bottomPadding: root.listEndPadding
                    spacing: StylePopover.listRowSpacing

                    PopoverSection {
                        visible: BluetoothState.connectedCount > 0
                        width: parent.width
                        label: "Connected"
                    }

                    Repeater {
                        model: BluetoothState.adapter ? BluetoothState.adapter.devices : 0

                        BluetoothDeviceRow {
                            required property var modelData

                            x: root.fillInset
                            width: deviceColumn.width - root.fillInset * 2
                            device: modelData
                            visible: modelData.connected && !modelData.blocked
                        }
                    }

                    PopoverSection {
                        visible: BluetoothState.pairedIdleCount > 0
                        width: parent.width
                        topGap: BluetoothState.connectedCount > 0 ? StylePopover.sectionTopGap : 0
                        label: "Paired"
                    }

                    Repeater {
                        model: BluetoothState.adapter ? BluetoothState.adapter.devices : 0

                        BluetoothDeviceRow {
                            required property var modelData

                            x: root.fillInset
                            width: deviceColumn.width - root.fillInset * 2
                            device: modelData
                            visible: modelData.paired && !modelData.connected && !modelData.blocked
                        }
                    }

                    // Always present while the adapter is on, so scanning has a
                    // fixed home attached to the list it fills instead of a
                    // free-floating row above everything.
                    PopoverSection {
                        width: parent.width
                        topGap: BluetoothState.connectedCount > 0 || BluetoothState.pairedIdleCount > 0
                            ? StylePopover.sectionTopGap
                            : 0
                        label: "Nearby"

                        Button {
                            text: BluetoothState.discovering ? "Stop" : "Scan"
                            fontSize: StylePopover.captionSize
                            paddingHorizontal: StylePopover.ghostPaddingH
                            paddingVertical: StylePopover.ghostPaddingV
                            interactive: true
                            onClicked: BluetoothState.toggleScan()
                        }
                    }

                    PopoverMessage {
                        visible: BluetoothState.nearbyCount === 0
                        width: parent.width
                        height: StylePopover.listRowHeight
                        text: BluetoothState.discovering ? "Searching…" : "No devices found"
                    }

                    Repeater {
                        model: BluetoothState.adapter ? BluetoothState.adapter.devices : 0

                        BluetoothDeviceRow {
                            required property var modelData

                            x: root.fillInset
                            width: deviceColumn.width - root.fillInset * 2
                            device: modelData
                            visible: !modelData.paired && !modelData.connected && !modelData.blocked
                        }
                    }
                }
            }
        }
    }
}
