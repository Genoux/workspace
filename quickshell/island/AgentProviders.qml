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

    function signIn(name) {
        const commands = { claude: ["claude", "auth", "login"], codex: ["codex", "login"], gemini: ["gemini"] }
        if (commands[name]) {
            ShellActions.run(["ghostty", "--wait-after-command=true", "-e"].concat(commands[name]))
            collapseRequested()
        }
    }

    Column {
        id: body

        x: StyleIsland.fillInset
        y: StyleIsland.fillPaddingTop
        width: parent.width - x * 2
        spacing: StyleTokens.space4

        Repeater {
            model: Object.keys(root.agent.providers)

            Rectangle {
                id: row

                required property string modelData
                readonly property string label: root.agent.providers[modelData]
                readonly property string access: root.agent.access?.[modelData] ?? "unknown"
                readonly property bool current: modelData === root.agent.provider
                readonly property bool login: access === "signedOut" || access === "mismatch"
                readonly property bool missing: access === "unavailable" || (modelData === "ollama" && !root.agent.localModels.length)
                readonly property bool unknown: access === "unknown" && modelData !== "ollama"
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
                        if (root.agent.checking) return "Checking access…"
                        if (row.access === "noModels") return "No local models"
                        if (row.access === "offline") return "Server offline"
                        if (row.missing) return row.modelData === "ollama" ? "No models found" : "Not installed"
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
                        if (row.login)
                            root.signIn(row.modelData)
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
                        visible: !row.current && !row.login && !row.unknown
                        anchors.verticalCenter: parent.verticalCenter
                        source: IconRegistry.shellIcon("chevron-right")
                        size: StyleControl.iconSizeSm
                        tint: Colors.base04
                    }

                    FilledButton {
                        visible: row.login || row.unknown
                        enabled: !row.busy
                        text: row.access === "mismatch" ? "Switch account" : "Sign in"
                        onClicked: root.signIn(row.modelData)
                    }

                    FilledButton {
                        visible: row.current && !row.login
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
