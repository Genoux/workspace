import QtQuick
import qs
import qs.config

// A panel's primary action: a glyph over a one-line label, sized by the caller
// so a row of them divides its panel's width instead of huddling in the middle
// of it. Welled, the glyph stands in its own rounded well like an app icon,
// and hover lights that well instead of the travelling fill.
Rectangle {
    id: tile

    required property string label
    required property var iconSource
    // A tile that holds a value rather than firing an action becomes the
    // selected chip while that value is on.
    property bool active: false
    property bool welled: false
    // A row of a few welled tiles (the capture modes) lets each well span its
    // column, so the row reads as one set of buttons instead of islands of
    // icon floating in blank space.
    property bool wellSpans: false

    readonly property int iconSize: welled ? StylePopover.wellTileIconSize : StylePopover.tileIconSize
    readonly property bool hovered: tileArea.containsMouse
    readonly property color contentColor: active && !welled ? StyleControl.chipContent : Colors.base05

    signal activated()

    implicitHeight: welled ? StylePopover.wellTileHeight : StylePopover.tileHeight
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
        spacing: tile.welled ? StylePopover.wellTileLabelGap : StyleTokens.space4

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: !tile.welled ? tile.iconSize : (tile.wellSpans ? tile.width : StylePopover.wellTileWellSize)
            height: tile.welled ? StylePopover.wellTileWellSize : tile.iconSize
            radius: StylePopover.wellTileRadius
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
            font.pixelSize: tile.welled ? StylePopover.wellTileLabelSize : StyleTokens.fontSizeXs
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
