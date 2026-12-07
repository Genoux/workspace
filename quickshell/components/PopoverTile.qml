import QtQuick
import qs
import qs.config

// A panel's primary action: a glyph over a one-line label, sized by the caller
// so a row of them divides its panel's width instead of huddling in the middle
// of it. With `wellSize` set the glyph stands in its own rounded well, like an
// app icon, and hover lights that well instead of the travelling fill.
Rectangle {
    id: tile

    required property string label
    required property var iconSource
    // A tile that holds a value rather than firing an action becomes the
    // selected chip while that value is on.
    property bool active: false
    property int iconSize: StylePopover.tileIconSize
    property int wellSize: 0
    property int wellRadius: StyleTokens.radiusMd
    property int labelGap: StyleTokens.space4
    property int labelSize: StyleTokens.fontSizeXs

    readonly property bool welled: wellSize > 0
    readonly property bool hovered: tileArea.containsMouse
    readonly property color contentColor: active && !welled ? StyleControl.chipContent : Colors.base05

    signal activated()

    implicitHeight: welled ? stack.implicitHeight : StylePopover.tileHeight
    height: implicitHeight
    radius: StyleTokens.radiusMd
    // No fill at rest: hover is the travelling SlidingHighlight behind the
    // tile. Active outlasts the pointer, so it is state and one indicator
    // cannot express both.
    color: active && !welled ? StyleControl.chipFill : StyleTokens.transparent

    Behavior on color {
        ColorAnimation {
            duration: StyleTokens.motionFeedbackDuration
            easing.type: StyleTokens.easeFade
        }
    }

    Column {
        id: stack

        anchors.centerIn: parent
        spacing: tile.labelGap

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.welled ? tile.wellSize : tile.iconSize
            height: width
            radius: tile.wellRadius
            color: {
                if (!tile.welled)
                    return StyleTokens.transparent
                if (tile.active)
                    return StyleControl.chipFill
                return tile.hovered ? StyleTokens.alphaActive : StyleTokens.alphaLight
            }

            Behavior on color {
                ColorAnimation {
                    duration: StyleTokens.motionFeedbackDuration
                    easing.type: StyleTokens.easeFade
                }
            }

            ThemedIcon {
                anchors.centerIn: parent
                source: tile.iconSource
                size: tile.iconSize
                tint: tile.active ? StyleControl.chipContent : Colors.base05
            }
        }

        Text {
            width: tile.width
            text: tile.label
            color: tile.contentColor
            font.family: StyleTokens.fontSans
            font.pixelSize: tile.labelSize
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: tileArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.activated()
    }
}
