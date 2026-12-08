import QtQuick
import qs
import qs.config

// A battery drawn to its level, not a theme glyph picked from level buckets:
// the fill is the charge, so 82% and 61% read differently.
Item {
    id: root

    property real level: 1
    property bool charging: false
    property color tint: Colors.base07

    readonly property int bodyWidth: 20
    readonly property int bodyHeight: 10
    readonly property int bodyRadius: 3
    readonly property int nubWidth: 2
    readonly property int nubHeight: 4
    readonly property int fillInset: 2

    implicitWidth: bodyWidth + StyleTokens.space1 + nubWidth
    implicitHeight: bodyHeight

    Rectangle {
        id: body

        width: root.bodyWidth
        height: root.bodyHeight
        radius: root.bodyRadius
        color: StyleTokens.transparent
        border.width: StyleTokens.borderWidth
        border.color: Qt.alpha(root.tint, 0.5)

        Rectangle {
            x: root.fillInset
            y: root.fillInset
            height: parent.height - root.fillInset * 2
            width: Math.max(height / 2, Math.round((parent.width - root.fillInset * 2) * Math.max(0, Math.min(1, root.level))))
            radius: StyleTokens.innerRadius(body.radius, root.fillInset)
            color: root.charging ? Colors.base0B : root.tint
        }
    }

    Rectangle {
        anchors.verticalCenter: body.verticalCenter
        x: body.width + StyleTokens.space1
        width: root.nubWidth
        height: root.nubHeight
        radius: width / 2
        color: Qt.alpha(root.tint, 0.5)
    }
}
