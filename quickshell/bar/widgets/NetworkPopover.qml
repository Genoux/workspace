import QtQuick
import qs
import qs.components
import qs.config
import qs.services
// `Network` unqualified would resolve to the sibling bar widget of that name,
// not the service, so the service side stays namespaced.
import qs.services as Services

PopoverPanel {
    id: root

    flushBottom: true
    underFooter: WifiState.powered

    readonly property int popoverWidth: StylePopover.panelWidth
    readonly property string actionError: WifiState.errorPath ? "" : WifiState.errorText

    // The list only polls at speed while it is on screen, and a passphrase
    // field left open would be waiting for a keyboard that is no longer here.
    onActiveChanged: {
        WifiState.detailed = active
        if (active) {
            WifiState.clearError()
            WifiState.refresh()
        }
    }

    onDismissFinished: {
        if (!active)
            WifiState.passphrasePath = ""
    }

    Component.onDestruction: {
        if (active && !embedded) {
            WifiState.detailed = false
            WifiState.passphrasePath = ""
        }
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
                title: "Network"

                FilledButton {
                    visible: WifiState.readFailed
                    enabled: !WifiState.refreshing
                    text: "Try again"
                    onClicked: WifiState.refresh()
                }

                Row {
                    visible: !WifiState.readFailed
                    spacing: StyleTokens.space8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wi-Fi"
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                    }
                    Toggle {
                        Accessible.name: "Wi-Fi"
                        checked: WifiState.powered
                        interactive: WifiState.available && !WifiState.busy
                        onToggled: WifiState.togglePowered()
                    }
                }
            }

            // The bar icon can read as wired while this panel is about Wi-Fi.
            // Naming the cable keeps the panel honest about why the machine is
            // online even with the radio off.
            Item {
                width: parent.width
                visible: Services.Network.hasWired
                // The well sits as far from the separators as from the side.
                implicitHeight: StylePopover.listRowHeight + root.listStartPadding * 2
                height: implicitHeight

                Rectangle {
                    id: wiredIcon

                    anchors.left: parent.left
                    anchors.leftMargin: StylePopover.contentPaddingH
                    anchors.verticalCenter: parent.verticalCenter
                    width: StylePopover.rowGlyphWellSize
                    height: width
                    radius: StylePopover.rowGlyphWellRadius
                    color: StyleControl.selectionFill

                    ThemedIcon {
                        anchors.centerIn: parent
                        source: IconRegistry.networkIcon("ethernet")
                        tint: StyleControl.selectionContent
                    }
                }

                Column {
                    anchors.left: wiredIcon.right
                    anchors.leftMargin: StylePopover.rowGlyphGap
                    anchors.right: parent.right
                    anchors.rightMargin: StylePopover.contentPaddingH
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: StylePopover.rowLineGap

                    Text {
                        width: parent.width
                        text: "Ethernet"
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Services.Network.linkType === "wired" ? Font.Medium : Font.Normal
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: Services.Network.linkType === "wired" ? "Connected · in use" : "Connected"
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        elide: Text.ElideRight
                    }
                }
            }

            PopoverSeparator {
                width: parent.width
                visible: Services.Network.hasWired
            }

            PopoverMessage {
                visible: !WifiState.powered
                width: parent.width
                height: StylePopover.emptyStateHeight
                text: {
                    if (!WifiState.loaded)
                        return "Checking Wi-Fi…"
                    if (WifiState.readFailed)
                        return "Wi-Fi status unavailable"
                    if (!WifiState.available)
                        return "No Wi-Fi adapter"
                    return root.actionError || "Wi-Fi is off"
                }
            }

            PopoverMessage {
                visible: WifiState.powered && !!root.actionError
                width: parent.width
                text: root.actionError
            }

            // Scrolls as one list so the section eyebrows travel with their
            // rows; the panel keeps a fixed header above it.
            PanelFlickable {
                id: networkList
                underDock: root.embedded && root.underFooter

                visible: WifiState.powered
                width: parent.width
                height: visible ? root.listViewportHeight(networkColumn) : 0
                contentHeight: networkColumn.implicitHeight

                SlidingHighlight {
                    run: networkColumn
                }

                Column {
                    id: networkColumn

                    width: networkList.width
                    topPadding: root.listStartPadding
                    bottomPadding: root.listEndPadding
                    spacing: StylePopover.listRowSpacing

                    PopoverSection {
                        visible: !!WifiState.connectedNetwork
                        width: parent.width
                        label: "Connected"
                    }

                    // A single-item model rather than a row with a placeholder
                    // network: nothing to render means nothing instantiated.
                    Repeater {
                        model: WifiState.connectedNetwork ? [WifiState.connectedNetwork] : []

                        NetworkRow {
                            required property var modelData

                            x: root.fillInset
                            width: networkColumn.width - root.fillInset * 2
                            network: modelData
                        }
                    }

                    PopoverSection {
                        visible: WifiState.savedCount > 0
                        width: parent.width
                        topGap: WifiState.connectedNetwork ? StylePopover.sectionTopGap : 0
                        label: "Saved"
                    }

                    Repeater {
                        model: WifiState.savedNetworks

                        NetworkRow {
                            required property var modelData

                            x: root.fillInset
                            width: networkColumn.width - root.fillInset * 2
                            network: modelData
                        }
                    }

                    // Always present while the radio is on, so scanning has a
                    // fixed home attached to the list it fills instead of a
                    // free-floating control above everything.
                    PopoverSection {
                        width: parent.width
                        topGap: WifiState.connectedNetwork || WifiState.savedCount > 0
                            ? StylePopover.sectionTopGap
                            : 0
                        label: "Available"

                        Button {
                            text: WifiState.scanPending ? "Scanning…" : "Scan"
                            fontSize: StylePopover.captionSize
                            paddingHorizontal: StylePopover.ghostPaddingH
                            paddingVertical: StylePopover.ghostPaddingV
                            interactive: !WifiState.scanPending && !WifiState.busy
                            onClicked: WifiState.scan()
                        }
                    }

                    PopoverMessage {
                        visible: WifiState.openCount === 0 && !root.actionError
                        width: parent.width
                        height: StylePopover.listRowHeight
                        text: WifiState.scanPending ? "Searching…" : "No other networks found"
                    }

                    Repeater {
                        model: WifiState.openNetworks

                        NetworkRow {
                            required property var modelData

                            x: root.fillInset
                            width: networkColumn.width - root.fillInset * 2
                            network: modelData
                        }
                    }
                }
            }
        }
    }
}
