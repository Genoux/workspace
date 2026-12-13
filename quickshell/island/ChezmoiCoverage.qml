import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config

ColumnLayout {
    id: root

    required property var groups
    required property string notice
    required property bool different
    property bool showAll: false
    readonly property bool reviewing: different && !showAll
    readonly property var shownGroups: reviewing ? groups.filter(group => group.changed > 0) : groups
    required property bool canRestore
    signal reviewRequested()

    onVisibleChanged: if (!visible) showAll = false

    spacing: 0

    PanelTabs {
        Layout.fillWidth: true
        visible: root.different
        labels: ["Changes", "All settings"]
        currentIndex: root.showAll ? 1 : 0
        onSegmentSelected: index => root.showAll = index === 1
    }

    Text {
        Layout.fillWidth: true
        Layout.topMargin: StyleTokens.space12
        Layout.leftMargin: StylePopover.contentPaddingH
        Layout.rightMargin: StylePopover.contentPaddingH
        visible: root.reviewing && !!root.notice
        text: root.notice
        wrapMode: Text.Wrap
        color: Colors.base05
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowDetailSize
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: StylePopover.contentPaddingH
        Layout.rightMargin: StylePopover.contentPaddingH
        clip: true
        layer.enabled: contentHeight > height
        layer.effect: PanelEdgeFade { view: list; fadeTop: true }
        header: Item { height: StyleIsland.fillPaddingTop }
        footer: Item { height: root.reviewing && root.canRestore ? StyleIsland.dockGap : 0 }
        model: root.shownGroups
        boundsBehavior: Flickable.StopAtBounds
        onModelChanged: Qt.callLater(positionViewAtBeginning)

        delegate: RowLayout {
            id: group
            required property var modelData
            width: list.width
            height: StylePopover.rowHeight
            spacing: StyleTokens.space12

            ThemedIcon {
                size: StyleControl.iconSize
                source: IconRegistry.themeIcon(group.modelData.changed ? "dialog-information-symbolic" : "emblem-ok-symbolic")
                tint: group.modelData.changed ? Colors.base0A : Colors.base0B
            }

            Text {
                Layout.fillWidth: true
                text: group.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Colors.base07
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowTitleSize
            }

            Text {
                text: group.modelData.changed ? group.modelData.changed + (group.modelData.changed === 1 ? " change" : " changes")
                    : group.modelData.files === 1 ? "1 file" : group.modelData.files + " files"
                color: group.modelData.changed ? Colors.base0A : Colors.base04
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
            }
        }
    }

    FilledButton {
        Layout.fillWidth: true
        Layout.leftMargin: StyleIsland.fillInset
        Layout.rightMargin: StyleIsland.fillInset
        visible: root.reviewing && root.canRestore
        text: "Review in terminal"
        minimumHeight: StylePopover.rowHeight
        onClicked: root.reviewRequested()
    }
}
