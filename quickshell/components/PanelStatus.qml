import QtQuick
import qs
import qs.config

Item {
    id: root

    required property string heading
    required property url icon
    property string detail: ""
    property color accent: Colors.base04

    implicitHeight: content.implicitHeight
    height: implicitHeight

    Column {
        id: content
        anchors.centerIn: parent
        width: parent.width - StylePopover.headerInset * 2
        spacing: StyleTokens.space12

        ThemedIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            source: root.icon
            tint: root.accent
            size: StylePopover.actionHeight
        }

        Column {
            width: parent.width
            spacing: StyleTokens.space6

            Text {
                width: parent.width
                text: root.heading
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleTokens.fontSizeLg
                font.weight: Font.Medium
                color: Colors.base07
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            Text {
                width: parent.width
                visible: !!root.detail
                text: root.detail
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
                color: Colors.base04
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }
        }
    }
}
