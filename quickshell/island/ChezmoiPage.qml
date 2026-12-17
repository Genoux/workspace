import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.config

Item {
    id: root

    property bool active: false
    property string detail: ""
    property int method: 0
    property var snapshot: null
    property date checkedAt
    onSnapshotChanged: if (snapshot?.state === "ready") checkedAt = new Date()
    property bool comparing: false
    readonly property string previewHelper: Quickshell.env("QS_CHEZMOI_PREVIEW_HELPER") || ""
    readonly property bool inspectOnly: previewHelper !== ""
    readonly property string helper: previewHelper || ShellActions.dotfilesBin + "dotfiles-chezmoi"
    readonly property bool busy: query.running
    readonly property bool ready: snapshot?.state === "ready"
    readonly property bool setup: snapshot?.state === "unconfigured"
    readonly property int managed: snapshot?.managed ?? 0
    readonly property var groups: snapshot?.groups ?? []
    readonly property int changed: snapshot?.changed ?? 0
    readonly property bool different: changed > 0
    readonly property bool onlineAvailable: !!snapshot?.remote && !inspectOnly
    readonly property string reviewNotice: {
        switch (snapshot?.reason) {
        case "protected": return "Some settings belong to the desktop. Chezmoi will leave them alone."
        case "removal": return "Restoring would delete files. Review them manually before making changes."
        case "script": return "These settings include a script. Review it manually before running it."
        case "manual": return "These settings need a manual check. Nothing has been replaced."
        }
        if (!different) return ""
        if (inspectOnly) return "Preview only. Your current settings are unchanged."
        return "Restore your saved settings in the terminal. You’ll confirm each change first."
    }
    signal pageRequested(string pageId)
    signal collapseRequested()

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: header.height + StyleIsland.moreGridHeight + StyleIsland.pagePaddingBottom
    width: implicitWidth
    height: implicitHeight

    function refresh(online = false) {
        if (busy)
            return
        comparing = online && onlineAvailable
        query.running = true
    }

    function terminal(action) {
        if (inspectOnly || busy)
            return
        ShellActions.run(["ghostty", "--wait-after-command=true", "-e", helper, action])
        collapseRequested()
    }

    Connections {
        target: Qt.application
        function onStateChanged() {
            if (root.active && !root.detail && Qt.application.state === Qt.ApplicationActive)
                root.refresh()
        }
    }

    onActiveChanged: {
        detail = ""
        if (active)
            refresh()
    }

    onReadyChanged: detail = ""

    function readSummary(text) {
        try {
            const result = JSON.parse(text)
            if (["missing", "unconfigured", "customDestination", "error"].includes(result?.state))
                return result
            if (result?.state === "ready" && Array.isArray(result.groups)
                && Number.isInteger(result.managed) && Number.isInteger(result.changed))
                return result
        } catch (error) {
            console.warn("Invalid Chezmoi summary")
        }
        return { state: "error" }
    }

    Process {
        id: query
        // QuickShell 0.3.2 omits onExited when the executable is missing.
        command: ["env", root.helper, root.comparing ? "compare-online" : "summary"]
        stdout: StdioCollector { id: summary }
        onExited: exitCode => {
            root.snapshot = exitCode === 0 ? root.readSummary(summary.text) : { state: "error" }
            if (root.comparing && root.ready && root.active)
                root.detail = "online"
        }
    }

    PopoverHeader {
        id: header
        width: parent.width
        title: {
            switch (root.detail) {
            case "coverage": return "Your settings"
            case "online": return "Online copy"
            case "connection": return "Connection"
            case "switch": return "Change source"
            default: return "Chezmoi"
            }
        }

        Row {
            spacing: StyleTokens.space6

            FilledButton {
                visible: !root.detail && (root.snapshot?.state === "error" || root.snapshot?.state === "customDestination")
                enabled: !root.busy
                text: "Settings"
                Accessible.name: "Chezmoi connection settings"
                onClicked: root.detail = "connection"
            }

            FilledButton {
                text: root.detail ? "Back" : "More"
                iconSource: IconRegistry.shellIcon("chevron-left")
                iconTextSpacing: StyleTokens.space4
                Accessible.name: root.detail === "switch" ? "Back to connection"
                    : root.detail ? "Back to Chezmoi" : "Back to More"
                onClicked: {
                    if (root.detail)
                        root.detail = root.detail === "switch" ? "connection" : ""
                    else
                        root.pageRequested("more")
                }
            }
        }
    }

    Item {
        anchors.top: header.bottom
        width: parent.width
        height: StyleIsland.moreGridHeight

        ChezmoiOverview {
            anchors.fill: parent
            visible: root.ready && !root.detail
            checkedAt: root.checkedAt
            sourceName: root.snapshot?.sourceName ?? ""
            managed: root.managed
            changed: root.changed
            groups: root.groups
            onlineAvailable: root.onlineAvailable
            onlineResult: root.snapshot?.online ?? ""
            localEdits: root.snapshot?.localEdits === true
            busy: root.busy
            comparing: root.comparing
            onBrowse: root.detail = "coverage"
            onCheck: root.refresh(root.onlineAvailable)
            onConfigure: root.detail = "connection"
        }

        ChezmoiCoverage {
            anchors.fill: parent
            visible: root.detail === "coverage"
            groups: visible ? root.groups : []
            different: root.different
            notice: root.reviewNotice
            canRestore: root.different && !root.snapshot?.reason && !root.inspectOnly
            onReviewRequested: root.terminal("review")
        }

        ChezmoiOnline {
            visible: root.detail === "online"
            anchors.fill: parent
            snapshot: root.snapshot
            busy: root.busy
            onRetry: root.refresh(true)
            onReview: root.terminal("incoming")
        }

        ChezmoiConnection {
            visible: root.detail === "connection"
            anchors.fill: parent
            snapshot: root.snapshot
            inspectOnly: root.inspectOnly
            onChangeRequested: root.detail = "switch"
            onEditRequested: root.terminal("configure")
            onFolderRequested: {
                if (root.inspectOnly || root.busy)
                    return
                ShellActions.run([root.helper, "folder"])
                root.collapseRequested()
            }
        }

        ColumnLayout {
            visible: root.setup || root.detail === "switch"
            anchors.fill: parent
            spacing: 0

            PanelTabs {
                Layout.fillWidth: true
                labels: ["GitHub", "URL", "Local folder"]
                currentIndex: root.method
                onSegmentSelected: index => root.method = index
            }

            PanelStatus {
                Layout.fillWidth: true
                Layout.fillHeight: true
                icon: IconRegistry.themeIcon("chezmoi-symbolic")
                heading: root.setup ? "Connect your dotfiles"
                    : ["Switch to a GitHub repository", "Use a repository link", "Use a local folder"][root.method]
                detail: !root.setup
                    ? "Review the new source in the terminal. Your current folder stays in place. Nothing is applied automatically."
                    : [
                    "Sign in with GitHub and choose a trusted repository. Review it before connecting.",
                    "Enter an HTTPS link to a trusted repository. You can review it before connecting.",
                    "Choose your Chezmoi folder on this device. The folder stays where it is."
                ][root.method]
            }

            FilledButton {
                Layout.fillWidth: true
                Layout.leftMargin: StyleIsland.fillInset
                Layout.rightMargin: StyleIsland.fillInset
                visible: !root.inspectOnly
                minimumHeight: StylePopover.rowHeight
                active: true
                enabled: !root.busy
                text: "Continue in terminal"
                onClicked: root.terminal((root.setup && !root.snapshot?.existing ? "" : "switch-") + ["github", "url", "local"][root.method])
            }
        }

        Column {
            visible: !root.ready && !root.setup && !root.detail
            anchors.centerIn: parent
            width: parent.width - StyleIsland.pagePaddingH * 2
            spacing: StyleTokens.space16

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: StyleTokens.fontSans
                font.pixelSize: StylePopover.rowTitleSize
                color: Colors.base05
                wrapMode: Text.Wrap
                text: {
                    switch (root.snapshot?.state) {
                    case "missing": return "Install Chezmoi to get started."
                    case "customDestination": return "These dotfiles target another folder. Review them in a terminal."
                    case "error": return "Couldn’t read your settings. Check your connection or configuration in Settings."
                    default: return "Checking files…"
                    }
                }
            }

            FilledButton {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !!root.snapshot
                enabled: !root.busy
                text: root.busy ? "Checking…" : "Try again"
                onClicked: root.refresh()
            }
        }
    }
}
