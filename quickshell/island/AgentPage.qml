import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    property bool active: false
    property bool picking: false
    property bool confirmingClear: false
    readonly property bool showPicker: !agent.online || (agent.directChat ? picking : agent.selectable && (picking || agent.needsSetup))
    Connections {
        target: root.agent
        function onClearingChanged() {
            if (!root.agent.clearing && root.agent.online && !root.agent.clearProblem && root.empty && root.active)
                newChatNotice.restart()
        }
        function onCanClearChanged() {
            if (!root.agent.canClear)
                root.confirmingClear = false
        }
        function onSwitchingChanged() {
            if (!root.agent.switching && !root.agent.problem)
                root.picking = false
        }
    }

    Timer {
        id: newChatNotice
        interval: 2600
    }

    onEmptyChanged: if (!empty) newChatNotice.stop()
    onShowPickerChanged: if (showPicker) newChatNotice.stop()

    signal collapseRequested()
    signal suggested(string prompt)

    readonly property var agent: Services.MachineAgent
    readonly property bool empty: agent.turns.count === 0 && !agent.live
    readonly property string providerName: agent.providers[agent.provider] ?? "Provider"

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: content.implicitHeight
    width: implicitWidth
    height: implicitHeight

    onActiveChanged: {
        if (!active) {
            confirmingClear = false
            newChatNotice.stop()
            return
        }

        agent.connect()
        conversation.follow()
    }

    Binding {
        target: root.agent
        property: "choosing"
        value: true
        when: root.active && (root.showPicker || root.confirmingClear)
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
            title: !root.showPicker ? (root.agent.directChat ? root.providerName : "Agent")
                : providers.editing ? root.agent.providers[providers.editing] + " model" : "Providers"

            Row {
                spacing: StyleTokens.space8

                FilledButton {
                    visible: !root.agent.online || (root.showPicker && !providers.editing && root.agent.needsSetup)
                    enabled: !root.agent.checking
                    text: !root.agent.online ? "Reconnect" : root.agent.checking ? "Checking…" : "Refresh"
                    onClicked: root.agent.connect()
                }

                FilledButton {
                    visible: root.agent.online && root.showPicker && (!!providers.editing || !root.agent.needsSetup)
                    text: providers.editing ? "Cancel" : "Done"
                    onClicked: {
                        if (providers.editing)
                            providers.editing = ""
                        else
                            root.picking = false
                    }
                }

                HeaderIconButton {
                    visible: !root.showPicker && root.agent.canClear
                    active: root.confirmingClear || activeFocus
                    enabled: !root.agent.clearing
                    iconSource: IconRegistry.themeIcon("chat-compose-symbolic")
                    Accessible.name: "New chat"
                    onClicked: {
                        root.agent.clearProblem = ""
                        root.confirmingClear = !root.confirmingClear
                    }
                }

                HeaderIconButton {
                    visible: !root.showPicker && (root.agent.selectable || root.agent.directChat)
                    enabled: !root.agent.working && !root.agent.switching && !root.confirmingClear
                    iconSource: Qt.resolvedUrl("../assets/providers/" + root.agent.provider + ".svg")
                    Accessible.name: root.providerName + ", change provider or model"
                    onClicked: {
                        root.picking = true
                        root.agent.refresh()
                    }
                }
            }
        }

        AgentProviders {
            id: providers
            width: parent.width
            visible: root.showPicker
            onCollapseRequested: root.collapseRequested()
            onCloseRequested: root.picking = false
        }

        Item {
            width: parent.width
            visible: !root.showPicker && (!root.empty || root.confirmingClear)
            height: StyleIsland.agentConversationHeight
                + (root.confirmingClear ? StyleIsland.dockComposerFooterHeight - StyleIsland.footerHeight : 0)

            AgentClearSession {
                id: confirmation

                anchors.bottom: parent.bottom
                x: StyleIsland.fillInset
                width: parent.width - x * 2
                visible: root.confirmingClear
                provider: root.providerName
                onCancelled: root.confirmingClear = false
            }

            PanelFlickable {
                id: conversation

                // Follows the end while it is in view; scrolling up to read
                // stops that until the reader scrolls back down.
                property bool pinned: true

                function follow() {
                    pinned = true
                    contentY = Math.max(0, contentHeight - height)
                }

                width: parent.width
                height: parent.height - (confirmation.visible ? confirmation.height : 0)
                onHeightChanged: if (pinned) follow()
                contentHeight: turns.implicitHeight + StyleIsland.padding * 2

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

                    AgentActivity {
                        width: turns.width
                        visible: root.agent.working
                        active: root.active
                        label: root.agent.phase
                    }
                }
            }
        }

        AgentWelcome {
            visible: root.empty && !root.showPicker && !root.confirmingClear
            width: parent.width
            agent: root.agent
            fresh: newChatNotice.running
            onSuggested: prompt => root.suggested(prompt)
            onSignInRequested: providers.launch(root.agent.provider, "login")
        }
    }
}
