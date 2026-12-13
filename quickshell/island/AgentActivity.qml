import QtQuick
import qs
import qs.config

Row {
    id: root

    required property string label
    property bool active: true

    spacing: StyleTokens.space10

    AgentDots {
        id: dots

        anchors.verticalCenter: parent.verticalCenter
        running: root.active
        bouncing: true
        color: Colors.base0D
        Accessible.ignored: true
    }

    Text {
        width: Math.min(implicitWidth, root.width - dots.width - root.spacing)
        text: root.label
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Colors.base05
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowDetailSize
    }
}
