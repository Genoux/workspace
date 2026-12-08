import QtQuick
import qs
import qs.config

// A leaf off a desk calendar, as in Pond: the weekday quiet over the date, in
// a square. The surface it stands on chooses its fill and corner.
Rectangle {
    id: root

    required property date date
    property int size: StyleTokens.fontSizeDisplay

    width: size
    height: size
    border.width: StyleTokens.borderWidth
    border.color: StyleOverlay.edge

    Column {
        anchors.centerIn: parent

        EyebrowLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.date, "ddd")
            font.pixelSize: StyleTokens.fontSizeXs
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.date, "d")
            color: Colors.base07
            font.family: StyleTokens.fontSans
            font.pixelSize: StyleTokens.fontSizeLg
            font.weight: Font.Medium
            font.features: ({ "tnum": 1 })
        }
    }
}
