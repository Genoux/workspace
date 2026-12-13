import QtQuick
import qs
import qs.components
import qs.config
import qs.services

Rectangle {
    id: row

    required property var node

    readonly property bool muted: AudioState.mutedOf(node)
    readonly property bool hovered: hover.hovered

    implicitHeight: StylePopover.streamRowHeight
    height: implicitHeight
    radius: StylePopover.listRowRadius
    color: StyleTokens.transparent

    HoverHandler { id: hover }

    Rectangle {
        id: well
        anchors.left: parent.left
        anchors.leftMargin: StylePopover.rowInset
        anchors.verticalCenter: parent.verticalCenter
        width: StylePopover.rowGlyphWellSize
        height: width
        radius: StylePopover.rowGlyphWellRadius
        color: StyleTokens.alphaLight

        ThemedIcon {
            anchors.centerIn: parent
            size: StylePopover.streamIconSize
            source: AudioState.isPlaybackStream(row.node) ? IconRegistry.streamIcon(row.node?.properties) : ""
        }
    }

    Button {
        id: muteButton

        anchors.right: parent.right
        anchors.rightMargin: StyleTokens.space8
        anchors.verticalCenter: parent.verticalCenter
        iconSize: StyleControl.iconSizeMd
        paddingHorizontal: StyleTokens.space8
        iconSource: IconRegistry.volumeIcon(level.shownValue, row.muted, true)
        foreground: row.muted ? Colors.base0D : Colors.base05
        interactive: true
        Accessible.name: (row.muted ? "Unmute " : "Mute ") + name.text
        onClicked: AudioState.toggleMute(row.node)
    }

    Item {
        anchors.left: well.right
        anchors.leftMargin: StylePopover.rowGlyphGap
        anchors.right: muteButton.left
        anchors.rightMargin: StyleTokens.space8
        anchors.verticalCenter: parent.verticalCenter
        height: name.implicitHeight + level.height

        Text {
            id: name
            anchors.left: parent.left
            anchors.right: percent.left
            anchors.rightMargin: StyleTokens.space8
            text: AudioState.streamLabel(row.node)
            textFormat: Text.PlainText
            color: Colors.base05
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowTitleSize
            elide: Text.ElideRight
        }

        Text {
            id: percent
            anchors.right: parent.right
            anchors.baseline: name.baseline
            text: Math.round(level.shownValue * 100) + "%"
            color: level.scrubbing ? Colors.base0D : Colors.base04
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            font.features: ({ "tnum": 1 })
        }

        Slider {
            id: level

            anchors.bottom: parent.bottom
            width: parent.width
            height: StylePopover.streamSliderHeight
            Accessible.name: name.text + " volume"
            wheelEnabled: false
            showHandle: true
            value: AudioState.volumeOf(row.node)
            opacity: row.muted ? StyleTokens.opacityDisabled : 1
            onMoved: volume => AudioState.setVolume(row.node, volume)
        }
    }
}
