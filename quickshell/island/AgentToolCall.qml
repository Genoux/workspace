import QtQuick
import qs
import qs.components
import qs.config

// One tool call: what ran and how it went on one line; opened, what it was
// given and what came back.
Rectangle {
    id: root

    required property var step
    property bool open: false

    signal toggled()

    readonly property bool running: step.state === "running"
    readonly property bool failed: step.state === "failed"
    // A one-line command is already the header; only a longer input is worth
    // opening the card for.
    readonly property string extraInput: (step.input ?? "") === (step.detail ?? "") ? "" : step.input ?? ""
    readonly property bool hasDetail: extraInput.length > 0 || (step.output ?? "").length > 0
    readonly property var glyphs: ({
        "Bash": "utilities-terminal-symbolic",
        "Read": "text-x-generic-symbolic",
        "Edit": "document-edit-symbolic",
        "MultiEdit": "document-edit-symbolic",
        "Write": "document-edit-symbolic",
        "NotebookEdit": "document-edit-symbolic",
        "Grep": "system-search-symbolic",
        "Glob": "system-search-symbolic",
        "WebFetch": "web-browser-symbolic",
        "WebSearch": "web-browser-symbolic"
    })

    height: StyleIsland.agentToolHeight + body.height
    radius: StyleIsland.agentToolRadius
    color: header.containsMouse && hasDetail ? StyleTokens.alphaActive : StyleIsland.cardFill

    Behavior on color {
        ColorAnimation {
            duration: StyleTokens.motionFeedbackDuration
            easing.type: StyleTokens.easeFade
        }
    }

    MouseArea {
        id: header

        width: parent.width
        height: StyleIsland.agentToolHeight
        hoverEnabled: true
        cursorShape: root.hasDetail ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.hasDetail
        onClicked: root.toggled()
    }

    Row {
        x: StyleIsland.agentBubblePaddingH
        width: parent.width - StyleIsland.agentBubblePaddingH * 2
        height: StyleIsland.agentToolHeight
        spacing: StyleIsland.agentToolGap

        ThemedIcon {
            anchors.verticalCenter: parent.verticalCenter
            source: IconRegistry.themeIcon(root.glyphs[root.step.name] ?? "utilities-terminal-symbolic")
            size: StyleIsland.agentToolIconSize
            tint: root.failed ? Colors.base08 : Colors.base05
        }

        Text {
            id: toolName

            anchors.verticalCenter: parent.verticalCenter
            text: root.step.name ?? ""
            color: Colors.base05
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            font.weight: Font.DemiBold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - toolName.width - StyleIsland.agentToolIconSize * 3 - parent.spacing * 4
            text: root.step.detail ?? ""
            color: Colors.base04
            font.family: StyleTokens.fontMono
            font.pixelSize: StylePopover.rowDetailSize
            elide: Text.ElideRight
        }

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: StyleIsland.agentToolIconSize
            height: width

            AgentDots {
                anchors.centerIn: parent
                visible: root.running
                running: root.running
                dotSize: StyleIsland.agentDotGap
                spacing: StyleTokens.space1
            }

            ThemedIcon {
                anchors.centerIn: parent
                visible: !root.running
                source: IconRegistry.themeIcon(root.failed ? "window-close-symbolic" : "object-select-symbolic")
                size: StyleIsland.agentToolIconSize
                tint: root.failed ? Colors.base08 : Colors.base04
            }
        }

        ThemedIcon {
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.hasDetail ? 1 : 0
            source: IconRegistry.shellIcon("chevron-right")
            rotation: root.open ? 90 : 0
            size: StyleIsland.agentToolIconSize
            tint: Colors.base04
        }
    }

    Item {
        id: body

        y: StyleIsland.agentToolHeight
        width: parent.width
        height: root.open ? detail.implicitHeight : 0
        clip: true

        Behavior on height {
            NumberAnimation {
                duration: root.open ? StyleTokens.motionEnterDuration : StyleTokens.motionExitDuration
                easing.type: StyleTokens.easeStandard
            }
        }

        Column {
            id: detail

            x: StyleIsland.agentBubblePaddingH
            width: parent.width - StyleIsland.agentBubblePaddingH * 2
            bottomPadding: StyleIsland.agentBubblePaddingV
            spacing: StyleIsland.agentBubblePaddingV

            Text {
                width: parent.width
                visible: text.length > 0
                text: root.extraInput
                color: Colors.base05
                font.family: StyleTokens.fontMono
                font.pixelSize: StylePopover.captionSize
                wrapMode: Text.WrapAnywhere
            }

            Rectangle {
                width: parent.width
                height: StyleTokens.space1
                visible: root.extraInput.length > 0 && output.text.length > 0
                color: StyleTokens.alphaHairline
            }

            Text {
                id: output

                width: parent.width
                visible: text.length > 0
                text: root.step.output ?? ""
                color: root.failed ? Colors.base08 : Colors.base04
                font.family: StyleTokens.fontMono
                font.pixelSize: StylePopover.captionSize
                wrapMode: Text.WrapAnywhere
                maximumLineCount: StyleIsland.agentToolOutputLines
                elide: Text.ElideRight
            }
        }
    }
}
