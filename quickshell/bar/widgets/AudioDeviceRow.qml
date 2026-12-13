import QtQuick
import qs
import qs.components
import qs.config
import qs.services

// One selectable device in the output or input list, built like the Wi-Fi and
// Bluetooth rows: a glyph well naming the kind of device, which turns into the
// chip on the current one.
Item {
    id: row

    required property var node
    required property bool selected

    signal activated()

    // The list's travelling indicator paints the hover fill for the whole run.
    readonly property bool hovered: area.containsMouse

    implicitHeight: StylePopover.listRowHeight
    height: implicitHeight

    Rectangle {
        id: glyphWell

        anchors.left: parent.left
        anchors.leftMargin: StylePopover.contentPaddingH - row.x
        anchors.verticalCenter: parent.verticalCenter
        width: StylePopover.rowGlyphWellSize
        height: width
        radius: StylePopover.rowGlyphWellRadius
        color: row.selected ? StyleControl.selectionFill : StyleTokens.alphaLight

        Behavior on color {
            ColorAnimation {
                duration: StyleTokens.motionFeedbackDuration
                easing.type: StyleTokens.easeFade
            }
        }

        ThemedIcon {
            anchors.centerIn: parent
            source: IconRegistry.themeIcon(AudioState.deviceIcon(row.node))
            size: StyleControl.iconSize
            tint: row.selected ? StyleControl.selectionContent : Colors.base05
        }
    }

    Text {
        anchors.left: glyphWell.right
        anchors.leftMargin: StylePopover.rowGlyphGap
        anchors.right: parent.right
        anchors.rightMargin: StylePopover.contentPaddingH - row.x
        anchors.verticalCenter: parent.verticalCenter
        text: AudioState.label(row.node)
        color: row.selected ? Colors.base06 : Colors.base05
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowTitleSize
        font.weight: row.selected ? Font.Medium : Font.Normal
        elide: Text.ElideRight
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.activated()
    }
}
