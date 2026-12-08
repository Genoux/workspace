import QtQuick
import qs
import qs.config

// The time in the display serif, its meridiem small on the same baseline.
// Sized and placed by the digits' ink, not their line box: the serif's line
// box carries far more air above the digits than below, so a box centred or
// bottom-aligned left the time sitting low.
Item {
    id: root

    required property date date
    property int size: StyleTokens.fontSizeDisplay
    property color color: Colors.base07
    property color meridiemColor: Colors.base04

    readonly property var parts: Qt.formatDateTime(date, "h:mm AP").split(" ")
    readonly property rect ink: metrics.tightBoundingRect

    implicitWidth: ink.width + StyleTokens.space4 + meridiemText.implicitWidth
    implicitHeight: ink.height

    Text {
        id: timeText

        x: -root.ink.x
        y: -baselineOffset - root.ink.y
        text: root.parts[0]
        color: root.color
        font.family: StyleTokens.fontDisplay
        font.pixelSize: root.size
        font.features: ({ "lnum": 1, "tnum": 1 })
    }

    Text {
        id: meridiemText

        x: root.ink.width + StyleTokens.space4
        anchors.baseline: timeText.baseline
        text: root.parts[1]
        color: root.meridiemColor
        font.family: StyleTokens.fontSans
        font.pixelSize: StyleTokens.fontSizeXs
        font.weight: Font.Medium
    }

    TextMetrics {
        id: metrics

        font: timeText.font
        text: timeText.text
    }
}
