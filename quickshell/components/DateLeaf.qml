import QtQuick
import qs
import qs.config

// A leaf off a desk calendar, as in Pond: the weekday over the date, the date
// in the clock's serif, in a square. The surface it stands on chooses its fill,
// and its corner when the leaf sits at another inset than the rail's.
//
// The two lines are centred as one block by their ink, not their line boxes:
// the boxes carry air above the letters, the serif's most of all, and pushed
// the weekday against the top edge.
Rectangle {
    id: root

    required property date date

    readonly property rect weekdayInk: weekdayMetrics.tightBoundingRect
    readonly property rect numberInk: numberMetrics.tightBoundingRect
    readonly property int blockTop: Math.round((height - weekdayInk.height - StyleTokens.dateLeafGap - numberInk.height) / 2)

    width: StyleTokens.dateLeafSize
    height: StyleTokens.dateLeafSize
    radius: StyleTokens.radiusSm
    border.width: StyleTokens.borderWidth
    border.color: StyleOverlay.edge

    TextMetrics {
        id: weekdayMetrics

        font: weekdayText.font
        text: weekdayText.text
    }

    TextMetrics {
        id: numberMetrics

        font: numberText.font
        text: numberText.text
    }

    EyebrowLabel {
        id: weekdayText

        x: (root.width - root.weekdayInk.width) / 2 - root.weekdayInk.x
        y: root.blockTop - baselineOffset - root.weekdayInk.y
        verticalAlignment: Text.AlignTop
        text: Qt.formatDateTime(root.date, "ddd")
        color: Colors.base07
        font.pixelSize: StyleTokens.fontSizeXs
    }

    Text {
        id: numberText

        x: (root.width - root.numberInk.width) / 2 - root.numberInk.x
        y: root.blockTop + root.weekdayInk.height + StyleTokens.dateLeafGap - baselineOffset - root.numberInk.y
        text: Qt.formatDateTime(root.date, "d")
        color: Colors.base07
        font.family: StyleTokens.fontDisplay
        font.pixelSize: StyleTokens.dateLeafNumberSize
        font.features: ({ "lnum": 1, "tnum": 1 })
    }
}
