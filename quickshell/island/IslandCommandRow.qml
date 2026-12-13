import QtQuick
import qs
import qs.components
import qs.config

Rectangle {
    id: command
    required property string title
    required property string description
    required property url icon
    readonly property bool hovered: hit.containsMouse
    signal activated()

    width: parent.width
    height: StylePopover.listRowHeight + StyleTokens.space4
    radius: StyleIsland.fillRadius
    color: StyleTokens.transparent
    opacity: enabled ? 1 : StyleTokens.opacityDisabled

    IslandStatus {
        anchors.verticalCenter: parent.verticalCenter
        x: StylePopover.rowInset
        width: parent.width - x * 2
        icon: command.icon
        title: command.title
        detail: command.description
        accent: Colors.base04

        ThemedIcon {
            source: IconRegistry.shellIcon("chevron-right")
            size: StyleControl.iconSizeMd
            tint: command.hovered ? Colors.base07 : Colors.base04
        }
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: command.title
        Accessible.description: command.description
        Accessible.onPressAction: command.activated()
        onClicked: command.activated()
    }
}
