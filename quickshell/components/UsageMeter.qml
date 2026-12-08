import QtQuick
import qs
import qs.config

// A read-only usage figure: a label, the percentage, a thin meter and a
// detail line. No handle and no track well, so it never reads as a control.
Item {
    required property string label
    required property real value
    required property string detail
    required property color accent

    height: StylePopover.systemMetricHeight

    Column {
        anchors.fill: parent
        spacing: StyleTokens.space6

        EyebrowLabel {
            width: parent.width
            text: label
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: Math.round(value) + "%"
            color: Colors.base05
            font.family: StyleTokens.fontSans
            font.pixelSize: StyleTokens.fontSizeLg
            font.weight: Font.DemiBold
        }

        Rectangle {
            width: parent.width
            height: StylePopover.systemMeterHeight
            radius: height / 2
            color: StyleTokens.alphaHairline

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, value / 100))
                height: parent.height
                radius: parent.radius
                color: accent
            }
        }

        Text {
            width: parent.width
            text: detail
            color: Colors.base04
            font.family: StyleTokens.fontMono
            font.pixelSize: StyleTokens.fontSizeXs
            elide: Text.ElideRight
        }
    }
}
