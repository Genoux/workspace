import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

// The dock on the agent page: a back arrow and the field, in the track the
// tabs sat in.
Item {
    id: root

    property bool active: false

    signal back()
    signal collapseRequested()

    readonly property var agent: Services.MachineAgent
    // Enter sends; the only action that needs a button is stopping a turn.
    readonly property bool stops: agent.working && input.text.length === 0

    property var drafts: ({})
    property string draftKey: "claude:"

    Connections {
        target: root.agent
        function onConversationKeyChanged() {
            root.drafts[root.draftKey] = input.text
            root.draftKey = root.agent.conversationKey
            input.text = root.drafts[root.draftKey] ?? ""
        }
        function onChoosingChanged() {
            if (!root.agent.choosing && root.active)
                Qt.callLater(() => input.forceActiveFocus())
        }
    }

    function suggest(prompt) {
        if (!input.text.trim())
            input.text = prompt
        input.forceActiveFocus()
        input.cursorPosition = input.text.length
    }

    function submit() {
        if (!agent.online)
            agent.connect()
        else if (agent.ask(input.text))
            input.clear()
    }

    onActiveChanged: {
        if (active)
            Qt.callLater(() => input.forceActiveFocus())
    }

    Button {
        id: backButton

        x: StyleIsland.dockComposerInset
        anchors.verticalCenter: parent.verticalCenter
        width: StyleIsland.footerTabSize
        height: width
        iconSource: IconRegistry.themeIcon("go-previous-symbolic")
        foreground: Colors.base05
        minimumWidth: 0
        minimumHeight: 0
        interactive: true
        Accessible.name: "Back"
        onClicked: root.back()
    }

    TextInput {
        id: input

        anchors.left: backButton.right
        anchors.leftMargin: StyleIsland.dockComposerInset
        anchors.right: root.stops ? stopChip.left : parent.right
        anchors.rightMargin: StyleIsland.dockComposerInset
        anchors.verticalCenter: parent.verticalCenter
        color: Colors.base07
        font.family: StyleTokens.fontSans
        font.pixelSize: StyleIsland.agentReplySize
        selectByMouse: true
        readOnly: root.agent.choosing || root.agent.switching
        selectionColor: StyleTokens.alphaLight
        selectedTextColor: Colors.base07
        clip: true
        Accessible.name: placeholder.text

        onAccepted: root.submit()
        Keys.onEscapePressed: root.collapseRequested()

        Text {
            id: placeholder

            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: input.text.length === 0
            text: root.agent.needsSetup || root.agent.choosing ? "Choose a provider"
                : root.agent.working ? (root.agent.provider === "claude" ? "Add to the queue" : "Wait for reply")
                : "Ask " + root.agent.providers[root.agent.provider]
            color: Colors.base04
            font: input.font
            elide: Text.ElideRight
        }
    }

    Item {
        id: stopChip

        anchors.right: parent.right
        anchors.rightMargin: StyleIsland.dockComposerInset
        anchors.verticalCenter: parent.verticalCenter
        width: StyleIsland.footerTabSize
        height: width
        opacity: root.stops ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: StyleTokens.motionFeedbackDuration
                easing.type: StyleTokens.easeFade
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: StyleIsland.footerTabRadius
            color: StyleControl.chipFill
        }

        Button {
            anchors.fill: parent
            iconSource: IconRegistry.themeIcon("media-playback-stop-symbolic")
            foreground: StyleControl.chipContent
            hoverBackground: StyleTokens.transparent
            minimumWidth: 0
            minimumHeight: 0
            interactive: true
            Accessible.name: "Stop"
            onClicked: root.agent.interrupt()
        }
    }
}
