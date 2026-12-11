import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

// The machine's resident Claude session in the island: the conversation so
// far, whichever client asked each turn. The header names what the agent is
// doing right now; the dock below turns into its composer.
Item {
    id: root

    property bool active: false

    signal collapseRequested()

    readonly property var agent: Services.MachineAgent
    readonly property bool empty: agent.turns.count === 0 && !agent.live
    readonly property var suggestions: ["What's using my CPU?", "Any failed services?", "How much disk is free?"]

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: content.implicitHeight
    width: implicitWidth
    height: implicitHeight

    onActiveChanged: {
        if (!active)
            return

        agent.connect()
        conversation.follow()
    }

    Binding {
        target: root.agent
        property: "watched"
        value: true
        when: root.active
    }

    Column {
        id: content

        width: parent.width
        spacing: 0

        PopoverHeader {
            width: parent.width
            title: "Agent"

            Row {
                spacing: StyleTokens.space6

                Rectangle {
                    id: statusDot

                    anchors.verticalCenter: parent.verticalCenter
                    width: StyleIsland.agentStatusDotSize
                    height: width
                    radius: width / 2
                    color: !root.agent.online ? Colors.base08 : root.agent.working ? Colors.base07 : Colors.base0B

                    AgentBreath on opacity {
                        running: root.agent.working && statusDot.visible
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: StyleTokens.motionFeedbackDuration
                            easing.type: StyleTokens.easeFade
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.agent.phase
                    color: Colors.base04
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StyleTokens.fontSizeSm
                }
            }
        }

        PopoverSeparator {
            width: parent.width
        }

        Item {
            width: parent.width
            height: StyleIsland.agentConversationHeight

            Flickable {
                id: conversation

                // Follows the end while it is in view; scrolling up to read
                // stops that until the reader scrolls back down.
                property bool pinned: true

                function follow() {
                    pinned = true
                    contentY = Math.max(0, contentHeight - height)
                }

                anchors.fill: parent
                contentWidth: width
                contentHeight: turns.implicitHeight + StyleIsland.padding * 2
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                onMovementEnded: pinned = contentY >= contentHeight - height - 1
                onContentHeightChanged: {
                    if (pinned)
                        contentY = Math.max(0, contentHeight - height)
                }

                Column {
                    id: turns

                    x: StyleIsland.padding
                    y: StyleIsland.padding
                    width: conversation.width - StyleIsland.padding * 2
                    spacing: StyleIsland.agentTurnGap

                    Repeater {
                        model: root.agent.turns

                        AgentTurn {
                            required prompt
                            required workMs
                            required reply
                            required outcome
                            required error
                            required property string partsJson

                            width: turns.width
                            parts: JSON.parse(partsJson)
                        }
                    }

                    AgentTurn {
                        width: turns.width
                        visible: root.agent.live
                        live: true
                        prompt: root.agent.livePrompt
                        parts: root.agent.liveParts
                        workMs: root.agent.liveWorkMs
                        reply: root.agent.liveReply
                        outcome: "working"
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - StyleIsland.padding * 2
                spacing: StyleTokens.space8
                visible: root.empty

                ThemedIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: IconRegistry.themeIcon("sparkle-symbolic")
                    size: StyleIsland.agentEmptyIconSize
                    tint: Colors.base05
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.agent.online ? "Ask about this desktop" : "machine-agent isn't running"
                    color: Colors.base07
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StyleIsland.agentEmptyTitleSize
                    font.weight: Font.Medium
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.agent.online
                        ? "It reads the live system with tools and can change settings, files and services. It never wipes disks or discards your work."
                        : "Start the daemon, then send your question again."
                    color: Colors.base05
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StyleIsland.agentReplySize
                    lineHeight: StyleIsland.agentEmptyLineHeight
                    wrapMode: Text.Wrap
                }

                Item {
                    width: parent.width
                    height: StyleIsland.agentTurnGap - StyleTokens.space8
                    visible: root.agent.online
                }

                Column {
                    width: parent.width
                    spacing: StyleIsland.agentSuggestionGap

                    Repeater {
                        model: root.agent.online ? root.suggestions : []

                        Rectangle {
                            id: suggestion

                            required property string modelData

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: suggestionText.implicitWidth + StyleIsland.agentSuggestionPaddingH * 2
                            height: StyleIsland.agentSuggestionHeight
                            radius: height / 2
                            color: suggestionArea.containsMouse ? StyleTokens.alphaActive : StyleIsland.cardFill

                            Behavior on color {
                                ColorAnimation {
                                    duration: StyleTokens.motionFeedbackDuration
                                    easing.type: StyleTokens.easeFade
                                }
                            }

                            Text {
                                id: suggestionText

                                anchors.centerIn: parent
                                text: suggestion.modelData
                                color: Colors.base06
                                font.family: StyleTokens.fontSans
                                font.pixelSize: StyleIsland.agentReplySize
                            }

                            MouseArea {
                                id: suggestionArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.agent.ask(suggestion.modelData)
                            }
                        }
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: StyleIsland.pagePaddingBottom
        }
    }
}
