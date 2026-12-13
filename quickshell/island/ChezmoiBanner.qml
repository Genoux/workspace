import QtQuick
import qs
import qs.config

Rectangle {
    id: banner

    required property date checkedAt
    required property int managed
    required property int changed
    readonly property bool matches: changed === 0
    readonly property color accent: matches ? Colors.base0B : Colors.base0A

    radius: StyleIsland.fillRadius
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Qt.alpha(banner.accent, 0.11) }
        GradientStop { position: 1; color: Qt.alpha(banner.accent, 0.04) }
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: StyleTokens.space16
        width: parent.width - x * 2
        spacing: StyleTokens.space4

        Item {
            width: parent.width
            height: status.implicitHeight

            Text {
                id: status
                anchors.left: parent.left
                anchors.right: time.left
                anchors.rightMargin: StyleTokens.space8
                text: banner.matches ? "Device up to date"
                    : banner.changed === 1 ? "One change on this device" : banner.changed + " changes on this device"
                color: banner.accent
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowTitleSize
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                id: time
                anchors.right: parent.right
                anchors.baseline: status.baseline
                text: "Checked " + Qt.formatTime(banner.checkedAt, "HH:mm")
                color: Colors.base04
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleTokens.fontSizeCaption
                font.features: ({ "tnum": 1 })
            }
        }

        Text {
            width: parent.width
            text: !banner.matches ? "Your settings differ from the saved copy."
                : banner.managed === 1 ? "One file matches your saved copy."
                : banner.managed + " files match your saved copy."
            color: Colors.base05
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            wrapMode: Text.WordWrap
        }
    }
}
