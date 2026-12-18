import QtQuick
import qs
import qs.config
import qs.components
import qs.services as Services

Item {
    id: root

    signal collapseRequested()
    signal closeRequested()
    readonly property var agent: Services.MachineAgent
    property string editing: ""
    readonly property bool validModel: /^(?:[a-zA-Z0-9][a-zA-Z0-9_.:/-]{0,95})?$/.test(field.text)

    implicitHeight: body.implicitHeight + StyleIsland.fillPaddingTop

    onVisibleChanged: if (!visible) editing = ""

    Connections {
        target: root.agent
        function onOnlineChanged() { root.editing = "" }
        function onLocalModelsChanged() {
            if (root.editing === "ollama" && !root.agent.localModels.length)
                root.editing = ""
        }
    }

    function editModel(name) {
        editing = name
        if (name === "ollama")
            return
        field.text = name === agent.provider ? agent.modelName : ""
        field.forceActiveFocus()
        field.selectAll()
    }

    function launch(name, mode) {
        ShellActions.run(["ghostty", "--wait-after-command=true", "-e", ShellActions.dotfilesBin + "system-ai", name, mode])
        collapseRequested()
    }

    Column {
        id: body

        x: StyleIsland.fillInset
        y: StyleIsland.fillPaddingTop
        width: parent.width - x * 2
        spacing: StyleTokens.space4

        Text {
            width: parent.width
            visible: root.agent.standalone
            text: "Choose a provider to chat here. Sign in opens its terminal and asks before installing. Switching providers clears this chat."
            wrapMode: Text.Wrap
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            color: Colors.base04
        }

        Repeater {
            model: Object.keys(root.agent.providers).filter(name => !root.agent.standalone || name !== "ollama")

            Rectangle {
                id: row

                required property string modelData
                readonly property string label: root.agent.providers[modelData]
                readonly property string access: root.agent.access?.[modelData] ?? "unknown"
                readonly property bool current: root.agent.online && modelData === root.agent.provider
                readonly property bool login: access === "signedOut" || access === "mismatch"
                readonly property bool install: access === "unavailable" && modelData !== "ollama"
                readonly property bool missing: modelData === "ollama" && (access === "unavailable" || !root.agent.localModels.length)
                readonly property bool unknown: !root.agent.standalone && access === "unknown" && modelData !== "ollama"
                readonly property bool busy: root.agent.checking || root.agent.switching || root.agent.working

                visible: root.editing === ""
                width: body.width
                height: StylePopover.listRowHeight + StyleTokens.space6
                radius: StyleIsland.fillRadius
                color: hit.containsMouse ? StyleTokens.alphaActive
                    : current && !login && !missing ? Qt.alpha(unknown ? Colors.base0A : Colors.base0B, 0.10) : StyleTokens.transparent
                opacity: missing ? 0.52 : 1

                IslandStatus {
                    iconSize: StyleIsland.agentIconSize
                    anchors.left: parent.left
                    anchors.right: actions.left
                    anchors.leftMargin: StyleTokens.space8
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Qt.resolvedUrl("../assets/providers/" + row.modelData + ".svg")
                    title: row.label
                    accent: row.login ? Colors.base08 : row.unknown ? Colors.base0A
                        : row.current && !row.missing ? Colors.base0B : Colors.base04
                    detail: {
                        if (root.agent.standalone) return row.current ? "Selected" : "Chat here"
                        if (row.install) return "Not installed"
                        if (root.agent.checking) return "Checking access…"
                        if (row.access === "noModels") return "No local models"
                        if (row.access === "offline") return "Server offline"
                        if (row.missing) return "No models found"
                        if (row.access === "mismatch") return "Account mismatch"
                        if (row.login) return "Signed out"
                        if (row.unknown) return "Access unverified"
                        if (row.current && row.modelData === "ollama" && root.agent.needsSetup) return "Choose another model"
                        if (row.current) return "Selected  ·  " + (root.agent.modelName || "Default model")
                        if (row.modelData === "ollama") return "Choose a local model"
                        return row.access === "pinned" ? "Pinned account" : "Ready"
                    }
                }

                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !row.busy && !row.missing
                    cursorShape: Qt.PointingHandCursor
                    Accessible.name: row.label
                    onClicked: {
                        if (root.agent.standalone) {
                            root.agent.selectProvider(row.modelData, "")
                            root.closeRequested()
                        } else if (row.login || row.install)
                            root.launch(row.modelData, "login")
                        else if (row.modelData === "ollama")
                            root.editModel(row.modelData)
                        else if (row.current)
                            root.closeRequested()
                        else
                            root.agent.selectProvider(row.modelData, "")
                    }
                }

                Row {
                    id: actions
                    anchors.right: parent.right
                    anchors.rightMargin: StyleTokens.space8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: StyleTokens.space4
                    visible: !row.missing && !root.agent.checking

                    ThemedIcon {
                        visible: !root.agent.standalone && !row.current && !row.login && !row.unknown && !row.install
                        anchors.verticalCenter: parent.verticalCenter
                        source: IconRegistry.shellIcon("chevron-right")
                        size: StyleControl.iconSizeSm
                        tint: Colors.base04
                    }

                    FilledButton {
                        visible: root.agent.standalone || row.install || row.login || row.unknown
                        enabled: !row.busy
                        text: row.install ? "Install" : row.access === "mismatch" ? "Switch account" : "Sign in"
                        onClicked: root.launch(row.modelData, "login")
                    }

                    FilledButton {
                        visible: !root.agent.standalone && row.current && !row.login && !row.install
                        text: "Model"
                        enabled: !row.busy
                        onClicked: root.editModel(row.modelData)
                    }
                }
            }
        }

        ListView {
            id: models
            visible: root.editing === "ollama"
            width: parent.width
            height: Math.min(count, 5) * (StylePopover.rowHeight + spacing)
            clip: true
            layer.enabled: contentHeight > height
            layer.effect: PanelEdgeFade { view: models; fadeTop: true }
            spacing: StyleTokens.space4
            boundsBehavior: Flickable.StopAtBounds
            model: root.agent.localModels
            delegate: FilledButton {
                required property string modelData
                width: models.width
                minimumHeight: StylePopover.rowHeight
                Accessible.name: modelData
                text: label.elidedText
                TextMetrics {
                    id: label
                    text: modelData
                    elide: Text.ElideMiddle
                    elideWidth: models.width - 2 * StylePopover.filledButtonPaddingH
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StylePopover.rowDetailSize
                }
                active: root.agent.provider === "ollama" && root.agent.modelName === modelData
                enabled: !root.agent.switching && !root.agent.checking
                onClicked: root.agent.selectProvider("ollama", modelData)
            }
        }

        Column {
            visible: root.editing !== "" && root.editing !== "ollama"
            width: parent.width
            topPadding: StyleTokens.space12
            bottomPadding: StyleTokens.space12
            spacing: StyleTokens.space16

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowDetailSize
                text: "Enter a model ID or leave it blank to use the provider default."
                color: Colors.base04
            }

            Rectangle {
                width: parent.width
                height: StylePopover.fieldHeight + StyleTokens.space8
                radius: StyleIsland.fillRadius
                color: StyleIsland.cardFill

                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: StyleTokens.space12
                    anchors.rightMargin: StyleTokens.space12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StylePopover.rowDetailSize
                    color: root.validModel || !text ? Colors.base07 : Colors.base08
                    selectByMouse: true
                    maximumLength: 96
                    clip: true
                    Accessible.name: "Model identifier"
                    onAccepted: if (root.validModel) root.agent.selectProvider(root.editing, text)
                    Keys.onEscapePressed: root.editing = ""

                    Text {
                        visible: !field.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Default model"
                        font: field.font
                        color: Colors.base04
                    }
                }
            }

            FilledButton {
                anchors.right: parent.right
                text: field.text.length ? "Use model" : "Use default"
                enabled: root.validModel && !root.agent.switching
                active: enabled
                opacity: enabled ? 1 : 0.5
                onClicked: root.agent.selectProvider(root.editing, field.text)
            }
        }

        Text {
            visible: root.agent.problem !== ""
            width: parent.width
            wrapMode: Text.Wrap
            font.family: StyleTokens.fontSans
            font.pixelSize: StylePopover.rowDetailSize
            color: Colors.base08
            textFormat: Text.PlainText
            text: root.agent.problem
        }
    }
}
