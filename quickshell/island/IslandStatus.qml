import QtQuick
import qs
import qs.components
import qs.config

Item {
    id: root

    required property string title
    required property string detail
    required property color accent
    required property url icon
    property int iconSize: StyleControl.iconSizeMd
    default property alias actions: trailing.data

    implicitHeight: StylePopover.listRowHeight
    height: implicitHeight

    Rectangle {
        id: well
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: StylePopover.rowGlyphWellSize
        height: width
        radius: StylePopover.rowGlyphWellRadius
        color: Qt.alpha(root.accent, 0.14)

        ThemedIcon {
            anchors.centerIn: parent
            source: root.icon
            size: root.iconSize
            tint: root.accent
        }
    }

    Column {
        anchors.left: well.right
        anchors.leftMargin: StylePopover.rowGlyphGap
        anchors.right: trailing.left
        anchors.rightMargin: StyleTokens.space8
        anchors.verticalCenter: parent.verticalCenter
        spacing: StylePopover.rowLineGap

        Text {
            width: parent.width
            text: root.title
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: Colors.base07
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowTitleSize
            font.weight: Font.Medium
        }

        Text {
            width: parent.width
            text: root.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.accent
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
        }
    }

    Row {
        id: trailing
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: StyleTokens.space6
    }
}
