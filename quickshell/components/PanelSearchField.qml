import QtQuick
import qs
import qs.config

FocusScope {
    id: root

    required property string placeholder
    property alias text: field.text
    signal accepted()

    implicitWidth: StylePopover.panelWidth - StylePopover.listRowInset * 2
    implicitHeight: StylePopover.rowHeight

    Rectangle {
        anchors.fill: parent
        radius: StyleIsland.fillRadius
        color: StyleIsland.cardFill
        border.color: root.activeFocus ? StyleControl.selectionFill : StyleTokens.transparent

        ThemedIcon {
            id: lens
            anchors.left: parent.left
            anchors.leftMargin: StylePopover.rowInset
            anchors.verticalCenter: parent.verticalCenter
            source: IconRegistry.barControlIcon("launcher")
            tint: Colors.base04
            size: StyleControl.iconSizeMd
        }

        TextInput {
            id: field
            anchors.left: lens.right
            anchors.leftMargin: StyleTokens.space12
            anchors.right: parent.right
            anchors.rightMargin: StylePopover.rowInset
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            verticalAlignment: TextInput.AlignVCenter
            color: Colors.base07
            selectionColor: StyleControl.selectionFill
            selectedTextColor: StyleControl.selectionContent
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowTitleSize
            focus: true
            clip: true
            selectByMouse: true
            Accessible.name: root.placeholder
            onAccepted: root.accepted()

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.placeholder
                visible: !field.text
                font: field.font
                color: Colors.base04
            }
        }
    }
}
