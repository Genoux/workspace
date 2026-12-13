import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

Rectangle {
    id: root

    required property string provider
    readonly property var agent: Services.MachineAgent
    signal cancelled()

    radius: StyleIsland.fillRadius
    color: StyleIsland.cardFill
    height: content.implicitHeight + StyleTokens.space16 * 2

    Column {
        id: content

        x: StyleTokens.space16
        y: StyleTokens.space16
        width: parent.width - x * 2
        spacing: StyleTokens.space16

        AgentActivity {
            width: parent.width
            visible: root.agent.clearing
            label: "Starting a new chat"
        }

        Column {
            width: parent.width
            visible: !root.agent.clearing
            spacing: StyleTokens.space4

            Text {
                text: root.agent.clearProblem ? "Couldn’t start a new chat" : "Start a new chat?"
                color: Colors.base07
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleTokens.fontSizeLg
                font.weight: Font.Medium
            }

            Text {
                width: parent.width
                text: root.agent.clearProblem || "This clears the current " + root.provider + " conversation everywhere it’s open."
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.agent.clearProblem ? Colors.base08 : Colors.base04
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
            }
        }

        Row {
            anchors.right: parent.right
            visible: !root.agent.clearing
            spacing: StyleTokens.space8

            FilledButton {
                text: "Cancel"
                onClicked: root.cancelled()
            }

            FilledButton {
                text: root.agent.clearProblem ? "Try again" : "Start new chat"
                active: true
                enabled: root.agent.canClear && !root.agent.clearing
                onClicked: root.agent.clearSession()
            }
        }
    }
}
