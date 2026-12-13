import QtQuick
import qs
import qs.config

Rectangle {
    id: tile

    required property string label
    required property url iconSource
    property bool active: false
    readonly property bool hovered: hit.containsMouse
    readonly property color foreground: active ? StyleControl.selectionContent : Colors.base05
    signal activated()

    implicitHeight: StylePopover.captureTileHeight
    height: implicitHeight
    radius: StyleTokens.radiusMd
    color: active ? StyleControl.selectionFill : hovered ? StyleTokens.alphaActive : StyleTokens.alphaLight

    Behavior on color {
        ColorAnimation {
            duration: StyleTokens.motionFeedbackDuration
            easing.type: StyleTokens.easeFade
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: StyleTokens.space8

        ThemedIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            source: tile.iconSource
            size: StylePopover.tileIconSize
            tint: tile.foreground
        }

        Text {
            width: tile.width
            text: tile.label
            color: tile.foreground
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: tile.label
        Accessible.onPressAction: tile.activated()
        onClicked: tile.activated()
    }
}
