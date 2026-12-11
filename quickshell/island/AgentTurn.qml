import QtQuick
import qs
import qs.components
import qs.config

// One exchange with the agent, laid out as a conversation: the question on
// the right; on the left the work it did in order (its thinking between tool
// calls, and the calls) and then its answer. The work stays open while the
// agent is at it and folds into one line once the answer starts; a click
// opens it again.
Column {
    id: root

    property string prompt: ""
    property var parts: []
    property real workMs: 0
    property string reply: ""
    property string outcome: "done"
    property string error: ""
    property bool live: false

    property bool workOpen: false
    // Keyed by call id: a live turn rebuilds its cards on every event, and an
    // opened card has to stay open through that.
    property var openSteps: ({})
    readonly property bool working: live && reply.length === 0
    // A thinking summary can end in blank lines, and one can be nothing else.
    readonly property var shownParts: parts.filter(part => part.kind === "step" || part.text.trim().length > 0)
    readonly property bool workShown: shownParts.length > 0 && (working || workOpen)
    readonly property int toolCount: parts.filter(part => part.kind === "step").length

    function workLabel() {
        if (working)
            return toolCount > 0 ? "Working" : "Thinking"
        const seconds = Math.round(workMs / 1000)
        const verb = toolCount > 0 ? "Worked" : "Thought"
        const span = seconds > 0 ? `${verb} for ${seconds}s` : verb
        return toolCount > 0 ? `${span}, ${toolCount} ${toolCount === 1 ? "tool" : "tools"}` : span
    }

    function toggleStep(id) {
        openSteps = Object.assign({}, openSteps, { [id]: !openSteps[id] })
    }

    spacing: StyleIsland.agentPartGap

    FontMetrics {
        id: replyMetrics

        font.family: StyleTokens.fontSans
        font.pixelSize: StyleIsland.agentReplySize
    }

    AgentBubble {
        id: question

        anchors.right: parent.right
        fromOwner: true
        maximumWidth: root.width * StyleIsland.agentPromptReach

        Text {
            width: Math.min(implicitWidth, question.textReach)
            text: root.prompt
            textFormat: Text.PlainText
            color: StyleIsland.agentPromptText
            font: replyMetrics.font
            wrapMode: Text.Wrap
        }
    }

    Column {
        width: parent.width
        spacing: StyleIsland.agentPartGap
        visible: root.shownParts.length > 0

        // The glyph sits on the text edge; the hover fill reaches past it.
        Button {
            x: -paddingHorizontal
            interactive: !root.working
            iconSource: IconRegistry.themeIcon(root.workShown ? "pan-down-symbolic" : "pan-end-symbolic")
            iconSize: StyleIsland.agentToolIconSize
            text: root.workLabel()
            foreground: Colors.base04
            onClicked: root.workOpen = !root.workOpen
        }

        Item {
            width: parent.width
            height: root.workShown ? timeline.implicitHeight : 0
            clip: true

            Behavior on height {
                NumberAnimation {
                    duration: root.workShown ? StyleTokens.motionEnterDuration : StyleTokens.motionExitDuration
                    easing.type: StyleTokens.easeStandard
                }
            }

            Column {
                id: timeline

                width: parent.width
                spacing: StyleTokens.space6

                Repeater {
                    model: root.shownParts

                    Item {
                        id: part

                        required property var modelData
                        readonly property bool step: modelData.kind === "step"

                        width: timeline.width
                        height: step ? call.height : thought.implicitHeight

                        Rectangle {
                            visible: !part.step
                            width: StyleIsland.agentThoughtRule
                            height: parent.height
                            radius: width / 2
                            color: StyleTokens.alphaActive
                        }

                        Text {
                            id: thought

                            x: StyleIsland.agentThoughtRule + StyleIsland.agentToolGap
                            width: parent.width - x
                            visible: !part.step
                            text: part.step ? "" : part.modelData.text.trim()
                            color: Colors.base04
                            font.family: StyleTokens.fontSans
                            font.pixelSize: StyleTokens.fontSizeSm
                            wrapMode: Text.Wrap
                        }

                        AgentToolCall {
                            id: call

                            width: parent.width
                            visible: part.step
                            step: part.modelData
                            open: root.openSteps[part.modelData.id] === true
                            onToggled: root.toggleStep(part.modelData.id)
                        }
                    }
                }
            }
        }
    }

    AgentBubble {
        visible: root.working

        Item {
            width: dots.width
            height: replyMetrics.height

            AgentDots {
                id: dots

                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    AgentBubble {
        id: answer

        visible: root.reply.length > 0

        TextEdit {
            width: Math.min(implicitWidth, answer.textReach)
            text: root.reply
            textFormat: TextEdit.MarkdownText
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: Colors.base05
            selectionColor: StyleTokens.alphaLight
            selectedTextColor: Colors.base07
            font: replyMetrics.font
            onLinkActivated: link => Qt.openUrlExternally(link)
        }
    }

    Text {
        width: parent.width
        visible: root.outcome === "stopped" || root.outcome === "failed"
        text: root.outcome === "stopped" ? "Stopped" : root.error || "The agent could not answer."
        color: root.outcome === "failed" ? Colors.base08 : Colors.base04
        font.family: StyleTokens.fontSans
        font.pixelSize: StyleTokens.fontSizeSm
        wrapMode: Text.Wrap
    }
}
