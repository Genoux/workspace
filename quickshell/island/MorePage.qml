import QtQuick
import Quickshell
import qs
import qs.components
import qs.config
import qs.services as Services

// Laid out like macOS Tahoe's Control Center: one grid of square cells, each
// entry spanning as many as its weight earns, so the page has a lead instead
// of eight equal tiles.
Item {
    id: root

    property bool active: false

    signal pageRequested(string pageId)
    signal collapseRequested()

    // `span` is "large" (2×2), "wide" (2×1) or "small" (1×1, icon only).
    readonly property var entries: [
        { id: "calendar", label: "Calendar", icon: IconRegistry.themeIcon("calendar-symbolic"), column: 0, row: 0, span: "large" },
        { id: "weather", label: "Weather", icon: IconRegistry.weatherIcon(Services.WeatherState.icon), column: 2, row: 0, span: "wide" },
        { id: "system", label: "System", icon: IconRegistry.themeIcon("utilities-system-monitor-symbolic"), column: 2, row: 1, span: "small" },
        { id: "updates", label: "Updates", icon: IconRegistry.barControlIcon("dotfiles"), column: 3, row: 1, span: "small" },
        { id: "clipboard", label: "Clipboard", icon: IconRegistry.themeIcon("edit-paste-symbolic"), column: 0, row: 2, span: "wide" },
        { id: "info", label: "About", icon: IconRegistry.barControlIcon("info"), column: 2, row: 2, span: "small" },
        { id: "power", label: "Power", icon: IconRegistry.barControlIcon("power"), column: 3, row: 2, span: "small" }
    ]
    readonly property int gap: StyleIsland.tileGridGap
    readonly property real cell: (width - StyleIsland.fillInset * 2 - gap * (StyleIsland.moreColumns - 1)) / StyleIsland.moreColumns

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    function extent(cells) {
        return cells * cell + (cells - 1) * gap
    }

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: content.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Column {
        id: content

        width: parent.width
        spacing: 0

        PopoverHeader {
            width: parent.width
            title: "More"

            Row {
                spacing: StyleTokens.space4

                FilledButton {
                    iconSource: IconRegistry.barControlIcon("components")
                    active: Services.ComponentGallery.visible
                    Accessible.name: "Design"
                    onClicked: {
                        Services.ComponentGallery.toggle()
                        root.collapseRequested()
                    }
                }

                FilledButton {
                    iconSource: IconRegistry.themeIcon("sidebar-show-symbolic")
                    active: Services.SideRail.visible
                    Accessible.name: "Side rail"
                    onClicked: {
                        Services.SideRail.toggle()
                        root.collapseRequested()
                    }
                }
            }
        }

        PopoverSeparator {
            width: parent.width
        }

        Item {
            width: parent.width
            height: StyleIsland.fillInset + root.extent(StyleIsland.moreRows) + StyleIsland.pagePaddingBottom

            Repeater {
                model: root.entries

                Rectangle {
                    id: tile

                    required property var modelData
                    readonly property bool small: modelData.span === "small"
                    readonly property bool large: modelData.span === "large"

                    x: StyleIsland.fillInset + modelData.column * (root.cell + root.gap)
                    y: StyleIsland.fillInset + modelData.row * (root.cell + root.gap)
                    width: root.extent(small ? 1 : 2)
                    height: root.extent(large ? 2 : 1)
                    // Concentric with the glyph circle inside, so small and wide tiles are
                    // round-ended; the large one holds text and takes the fill corner.
                    radius: large ? StyleIsland.fillRadius : height / 2
                    color: tileArea.containsMouse ? StyleTokens.alphaActive : StyleTokens.alphaLight

                    Behavior on color {
                        ColorAnimation {
                            duration: StyleTokens.motionFeedbackDuration
                            easing.type: StyleTokens.easeFade
                        }
                    }

                    readonly property bool dated: modelData.id === "calendar"

                    ThemedIcon {
                        anchors.centerIn: parent
                        visible: tile.small
                        source: tile.modelData.icon
                        size: StylePopover.moreIconSize
                    }

                    // The calendar shows the day itself, as the rail's date
                    // chip does, in place of a glyph.
                    Column {
                        visible: tile.dated
                        x: StylePopover.moreLargePadding
                        y: StylePopover.moreLargePadding

                        EyebrowLabel {
                            text: Qt.formatDateTime(clock.date, "ddd")
                        }

                        Text {
                            text: Qt.formatDateTime(clock.date, "d")
                            color: Colors.base07
                            font.family: StyleTokens.fontSans
                            font.pixelSize: StylePopover.moreDaySize
                            font.weight: Font.Medium
                            font.features: { "tnum": 1 }
                        }
                    }

                    // Wide: the well beside the label. Large: the well at the
                    // top, the label at the foot.
                    Rectangle {
                        id: well

                        visible: !tile.small && !tile.dated
                        x: tile.large ? StylePopover.moreLargePadding : StylePopover.morePadding
                        y: tile.large ? StylePopover.moreLargePadding : StylePopover.morePadding
                        width: root.cell - StylePopover.morePadding * 2
                        height: width
                        radius: width / 2
                        color: StyleTokens.alphaActive

                        ThemedIcon {
                            anchors.centerIn: parent
                            source: tile.modelData.icon
                            size: StylePopover.moreIconSize
                        }
                    }

                    Text {
                        visible: !tile.small
                        anchors.left: tile.large ? parent.left : well.right
                        anchors.leftMargin: tile.large ? StylePopover.moreLargePadding : StylePopover.moreLabelGap
                        anchors.right: parent.right
                        anchors.rightMargin: tile.large ? StylePopover.moreLargePadding : StylePopover.morePadding
                        anchors.verticalCenter: tile.large ? undefined : parent.verticalCenter
                        anchors.bottom: tile.large ? parent.bottom : undefined
                        anchors.bottomMargin: StylePopover.moreLargePadding
                        text: tile.dated ? Qt.formatDateTime(clock.date, "MMMM") : tile.modelData.label
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: tileArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.name: tile.modelData.label
                        onClicked: root.pageRequested(tile.modelData.id)
                    }
                }
            }
        }
    }
}
