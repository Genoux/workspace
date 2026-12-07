import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    property bool active: false

    signal pageRequested(string pageId)
    signal collapseRequested()

    readonly property var entries: [
        { id: "clipboard", label: "Clipboard", icon: IconRegistry.themeIcon("edit-paste-symbolic") },
        { id: "calendar", label: "Calendar", icon: IconRegistry.themeIcon("calendar-symbolic") },
        { id: "weather", label: "Weather", icon: IconRegistry.weatherIcon(Services.WeatherState.icon) },
        { id: "system", label: "System", icon: IconRegistry.themeIcon("utilities-system-monitor-symbolic") },
        { id: "updates", label: "Updates", icon: IconRegistry.barControlIcon("dotfiles") },
        { id: "info", label: "About", icon: IconRegistry.barControlIcon("info") },
        { id: "power", label: "Power", icon: IconRegistry.barControlIcon("power") },
        { id: "components", label: "Design", icon: IconRegistry.barControlIcon("components"), action: () => Services.ComponentGallery.toggle() }
    ]
    readonly property int columns: StyleIsland.moreColumns
    readonly property int tileWidth: (width - StyleIsland.fillInset * 2 - StyleIsland.tileGridGap * (columns - 1)) / columns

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
        }

        PopoverSeparator {
            width: parent.width
        }

        Item {
            width: parent.width
            height: grid.implicitHeight + StyleIsland.moreRowGap + StyleIsland.pagePaddingBottom

            Grid {
                id: grid

                anchors.top: parent.top
                anchors.topMargin: StyleIsland.moreRowGap
                anchors.horizontalCenter: parent.horizontalCenter
                columns: root.columns
                columnSpacing: StyleIsland.tileGridGap
                rowSpacing: StyleIsland.moreRowGap

                Repeater {
                    model: root.entries

                    PopoverTile {
                        required property var modelData

                        width: root.tileWidth
                        label: modelData.label
                        iconSource: modelData.icon
                        iconSize: StyleIsland.moreIconSize
                        wellSize: StyleIsland.moreWellSize
                        wellRadius: StyleIsland.moreWellRadius
                        labelGap: StyleIsland.moreLabelGap
                        labelSize: StyleTokens.fontSizeSm
                        onActivated: {
                            if (!modelData.action) {
                                root.pageRequested(modelData.id)
                                return
                            }
                            modelData.action()
                            root.collapseRequested()
                        }
                    }
                }
            }
        }
    }
}
