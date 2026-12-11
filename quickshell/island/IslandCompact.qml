import QtQuick
import Quickshell
import qs
import qs.bar.widgets as Widgets
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    readonly property var player: Services.MediaPlayers.player
    readonly property bool hasMedia: !!player && Services.MediaPlayers.hasTrackMetadata(player)
    // Both flanks share a width so the time stays centred in the pill.
    readonly property int slotWidth: hasMedia ? Math.max(StyleIsland.activityArtSize, StyleCava.visualWidth) : 0

    // With media the flanks sit as close to the ends as the art sits to the
    // top and bottom; the clock alone keeps the wider padding.
    implicitWidth: clockMeasure.width
        + (slotWidth > 0 ? (StyleIsland.activityArtInset + slotWidth + StyleIsland.compactSpacing) * 2 : StyleIsland.compactPaddingH * 2)
    implicitHeight: StyleIsland.compactHeight

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Digits are not the same width, so measuring the live text would nudge the
    // whole pill every minute.
    TextMetrics {
        id: clockMeasure

        text: "88:88"
        font.family: StyleTokens.fontDisplay
        font.pixelSize: StyleTokens.fontSizeLg + StyleTokens.space2
        font.features: ({ "lnum": 1, "tnum": 1 })
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height / 2 - baselineOffset - clockMeasure.tightBoundingRect.y - clockMeasure.tightBoundingRect.height / 2)
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Colors.base05
        font: clockMeasure.font
    }

    Item {
        anchors.left: parent.left
        anchors.leftMargin: StyleIsland.activityArtInset
        anchors.verticalCenter: parent.verticalCenter
        width: root.slotWidth
        height: parent.height
        opacity: root.hasMedia ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: StyleTokens.motionFeedbackDuration
                easing.type: StyleTokens.easeFade
            }
        }

        ArtImage {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: StyleIsland.activityArtSize
            height: width
            radius: StyleIsland.activityArtRadius
            source: Services.MediaPlayers.artUrl(root.player)
                isIcon: Services.MediaPlayers.isSiteIcon(root.player)
        }
    }

    Item {
        anchors.right: parent.right
        anchors.rightMargin: StyleIsland.activityArtInset
        anchors.verticalCenter: parent.verticalCenter
        width: root.slotWidth
        height: parent.height
        opacity: root.hasMedia ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: StyleTokens.motionFeedbackDuration
                easing.type: StyleTokens.easeFade
            }
        }

        // Against the clock rather than the pill's end: the bars are narrower
        // than the art, and at the end their spare width widened the gap to
        // the clock past the art's.
        Widgets.CavaVisualizer {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            active: root.player ? root.player.isPlaying : false
        }
    }
}
