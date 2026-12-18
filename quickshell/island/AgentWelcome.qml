import QtQuick
import qs
import qs.components
import qs.config

Item {
    id: root

    required property var agent
    property bool fresh: false
    readonly property bool local: agent.provider === "ollama" || !!agent.directChat
    readonly property bool unverified: agent.online && !local && agent.access?.[agent.provider] === "unknown"
    readonly property var suggestions: local ? [
        { icon: "utilities-terminal-symbolic", prompt: "Explain a shell command" },
        { icon: "view-list-symbolic", prompt: "Help me plan a project" },
        { icon: "edit-paste-symbolic", prompt: "Summarize some notes" }
    ] : [
        { icon: "utilities-system-monitor-symbolic", prompt: "What’s using my CPU?" },
        { icon: "system-search-symbolic", prompt: "Any failed services?" },
        { icon: "folder-symbolic", prompt: "How much disk space is free?" }
    ]
    signal suggested(string prompt)
    signal signInRequested()

    implicitHeight: StyleIsland.agentConversationHeight
    height: implicitHeight

    Column {
        anchors.centerIn: parent
        width: parent.width - StyleIsland.pagePaddingH * 2
        spacing: StyleTokens.space20

        Column {
            width: parent.width
            spacing: StyleTokens.space8

            ThemedIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                source: IconRegistry.themeIcon(root.agent.online ? "sparkle-symbolic" : "network-wireless-offline-symbolic")
                size: StyleIsland.agentWelcomeIconSize
                tint: root.agent.online ? Colors.base0D : Colors.base04
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: !root.agent.online ? "Agent offline" : root.fresh ? "New chat started" : "How can I help?"
                font.family: StyleTokens.fontDisplay
                font.pixelSize: StyleTokens.fontSizeXl
                color: Colors.base07
            }

            Text {
                width: parent.width
                visible: text.length > 0
                text: {
                    if (root.agent.problem) return root.agent.problem
                    if (!root.agent.online) return "Reconnect to start a conversation."
                    if (root.unverified) return "Couldn’t verify access to " + root.agent.providers[root.agent.provider] + "."
                    if (root.agent.directChat) return "Recent messages are sent to " + root.agent.providers[root.agent.provider] + "."
                    if (root.local) return "Local chat · " + root.agent.modelName
                    return ""
                }
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
                color: root.agent.problem ? Colors.base08 : Colors.base04
            }
        }

        FilledButton {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.agent.online || root.unverified
            enabled: !root.agent.checking
            text: root.agent.online ? "Sign in" : "Retry"
            onClicked: root.agent.online ? root.signInRequested() : root.agent.connect()
        }

        Column {
            width: parent.width
            visible: root.agent.online
            spacing: StyleIsland.agentSuggestionGap

            Repeater {
                model: root.suggestions

                FilledButton {
                    required property var modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    minimumHeight: StylePopover.rowHeight
                    paddingHorizontal: StyleIsland.agentSuggestionPaddingH
                    radius: height / 2
                    iconSource: IconRegistry.themeIcon(modelData.icon)
                    iconTextSpacing: StyleTokens.space8
                    text: modelData.prompt
                    enabled: root.agent.canSend
                    onClicked: root.suggested(modelData.prompt)
                }
            }
        }
    }
}
