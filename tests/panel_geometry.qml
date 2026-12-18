import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import qs.components
import qs.config
import qs.island
import qs.rail
import qs.bar.widgets
import qs.services as Services

ShellRoot {
    Component { RailPanel {} }
    Component { IslandExpanded {} }
    SystemInfoPopover { id: about; embedded: true }
    VolumePopover {
        id: sound
        active: true
        embedded: true
    }
    PopoverHeader { id: header; title: "Sound"; width: StylePopover.panelWidth }
    PopoverTile { id: tile; width: 112; label: "Region"; iconSource: "" }
    MorePage { id: more }
    ChezmoiPage { id: files }
    MediaSourceLink {
        id: sourceLink
        player: QtObject {
            property string identity: "A long player name should never widen the control"
            property string desktopEntry: ""
            property bool canRaise: true
            property bool raised: false

            function raise() { raised = true }
        }
        onClicked: Services.MediaPlayers.focusSource(player)
    }
    AgentPage { id: chat }
    AgentReply {
        id: reply
        maximumWidth: 312
        markdown: ""
        Component.onCompleted: {
            const agent = Services.MachineAgent
            agent.connect()
            agent.provider = "codex"
            const intro = "I’ll check for failures."
            const detail = "**One recent failure** — the script was missing."
            agent.replay(["Checking.- **Home** — 383 GB free\n- **System** — 11 GB free\n\nYour projects have **383 GB available**.", intro + detail].map(reply => ({
                prompt: "Check", parts: [], workMs: 0, state: "done", reply
            })), Date.now())
            markdown = agent.turns.get(0).reply
            const expected = intro + "\n\n" + detail
            const saved = agent.turns.get(1).reply
            agent.startTurn("Check", Date.now())
            agent.take({ type: "text", delta: intro })
            agent.take({ type: "text", delta: detail })
            agent.take({ type: "text", delta: "\n\nDone." })
            if (saved !== expected || agent.liveReply !== expected + "\n\nDone.") {
                console.error("Codex reply boundaries failed")
                Qt.quit()
            }
            agent.replay([], Date.now())
        }
    }
    AgentWelcome {
        id: welcome
        width: StyleIsland.pageWidth
        property string draft: ""
        onSuggested: prompt => draft = prompt
        agent: QtObject {
            property string provider: "codex"
            property bool online: true
            property bool checking: false
            property bool canSend: true
            property string problem: ""
            property var access: ({ codex: "ready" })
        }
    }
    FilledButton { id: action; text: "Verify" }
    PanelSearchField { id: search; placeholder: "Filter" }
    SegmentedControl { id: tabs; labels: ["Input", "Output", "Apps"] }

    Timer {
        interval: 100
        running: true
        repeat: true
        property int step: 0
        property int deviceHeight: 0
        property int chatHeight: 0
        function findItem(item, type) {
            if (!item.visible)
                return null
            if (item instanceof type)
                return item
            for (const child of item.children) {
                const area = findItem(child, type)
                if (area)
                    return area
            }
            return null
        }

        onTriggered: {
            const list = findItem(sound, PanelFlickable)
            const level = findItem(sound, LevelBar)
            const strip = findItem(sound, PanelTabs)
            const apps = sound.tab === sound.appsTab
            const count = apps ? StylePopover.soundVisibleStreams : StylePopover.soundVisibleRows
            const pitch = sound.rowPitch
            const selected = sound.listStartPadding + Services.AudioState.sink * pitch
            const first = findItem(sound, apps ? AudioStreamRow : AudioDeviceRow)
            if (!list || !strip || !first || !level || sound.underFooter
                    || first.y !== sound.listStartPadding || first.y < StyleTokens.space8
                    || strip.mapToItem(sound, 0, strip.height).y !== list.mapToItem(sound, 0, 0).y
                    || list.height !== sound.listStartPadding + count * pitch - sound.rowSpacing + sound.listEndPadding
                    || list.mapToItem(sound, 0, list.height).y !== level.mapToItem(sound, 0, 0).y
                    || (!apps && (selected < list.contentY + sound.listStartPadding
                        || selected + first.height > list.contentY + list.height - sound.listEndPadding))) {
                console.error("Sound clipped", step, list?.height, list?.contentY, first?.y)
                Qt.quit()
                return
            }
            if (apps) {
                const slider = findItem(first, Slider)
                const control = findItem(slider, Controls.Slider)
                if (list.height !== deviceHeight || slider.height < 32 || slider.wheelEnabled || !slider.showHandle
                        || control.availableWidth !== slider.width || list.contentY !== 0
                        || slider.mapToItem(first, 0, slider.height).y > first.height) {
                    console.error("Mixer hit area failed")
                    Qt.quit()
                    return
                }
                for (const fraction of [0, 0.5, 1]) {
                    control.value = fraction
                    control.moved()
                    if (slider.shownValue !== fraction || Services.AudioState.volumeOf(first.node) !== fraction
                            || Services.AudioState.volumeOf(Services.AudioState.sink) !== 0.52) {
                        console.error("Mixer routed the wrong level", fraction)
                        Qt.quit()
                        return
                    }
                }
            }
            const dock = StyleIsland.footerTabCount * StyleIsland.footerTabSize
                + (StyleIsland.footerTabCount - 1) * StyleIsland.footerTabSpacing
                + 2 * (StyleIsland.footerTrackPadding + StyleIsland.footerInset)
            if (more.implicitHeight <= 0 || more.implicitHeight !== files.implicitHeight
                    || more.width !== files.width || dock !== more.width
                    || header.height < 68 || findItem(header, PopoverSeparator)?.width !== header.width
                    || tile.height !== StylePopover.captureTileHeight || tile.height >= tile.width
                    || StyleIsland.footerTabSize < 36 || action.height < 36
                    || action.fontSize < 14 || tabs.height < 42 || search.implicitHeight < 44
                    || StylePopover.listRowInset + StylePopover.rowInset !== StylePopover.contentPaddingH) {
                console.error("Panel geometry failed", step, more.implicitHeight, files.implicitHeight, dock)
                Qt.quit()
                return
            }
            switch (step++) {
            case 0:
                Services.Updates.lastUpdate = { version: "2026.12.05.4" }
                for (const version of ["2026.12.11.2-1-gabcdef0", "2026.12.13.1", "unknown"]) {
                    Services.Updates.status = { version }
                    const workspace = about.groups[1][0]
                    if (workspace.label !== "Workspace" || workspace.value !== (version === "unknown" ? "Unavailable" : version)) {
                        console.error("Incorrect workspace version", workspace.value)
                        Qt.quit()
                        return
                    }
                }
                const answer = reply.getText(0, reply.length)
                if (!answer.includes("Home") || answer.includes("Checking.-") || answer.includes("**")
                        || !reply.text.includes("font-weight:500;") || reply.text.includes("font-weight:700;")
                        || reply.width > reply.maximumWidth || !reply.selectByMouse) {
                    console.error("Agent reply formatting failed", answer, reply.text)
                    Qt.quit()
                    return
                }
                reply.markdown = "~~~sh\necho '**test**'\necho 'font-weight:700;'\n~~~"
                sourceLink.clicked(null)
                if (!sourceLink.enabled || !sourceLink.player.raised
                        || !sourceLink.iconOnly || !sourceLink.hasImageIcon
                        || sourceLink.width !== sourceLink.height || sourceLink.height < StylePopover.actionHeight) {
                    console.error("Media source link failed")
                    Qt.quit()
                    return
                }
                sourceLink.player.canRaise = false
                if (sourceLink.enabled) {
                    console.error("Media link enabled without a focus target")
                    Qt.quit()
                    return
                }
                Services.MachineAgent.selectable = true
                Services.MachineAgent.provider = "gemini"
                chatHeight = chat.implicitHeight
                deviceHeight = list.height
                Services.AudioState.sink = 6
                files.snapshot = { state: "ready", managed: 1, localEdits: true, groups: [{ name: "Vim", files: 1, changed: 0 }] }
                break
            case 1: {
                const code = reply.getText(0, reply.length)
                if (!code.includes("**test**") || !code.includes("font-weight:700;") || code.includes("~~~")) {
                    console.error("Agent reply changed literal code", code)
                    Qt.quit()
                    return
                }
                const agentHeader = findItem(chat, PopoverHeader)
                const logo = findItem(agentHeader, HeaderIconButton)
                const group = findItem(welcome, Column)
                const starter = findItem(welcome, FilledButton)
                if (findItem(agentHeader, AgentDots) || !logo?.iconOnly || !logo.iconSource.toString().endsWith("/gemini.svg")
                        || logo.width !== sourceLink.width || logo.height !== sourceLink.height
                        || logo.iconSize !== sourceLink.iconSize || logo.background !== sourceLink.background
                        || logo.hoverBackground !== sourceLink.hoverBackground
                        || !findItem(chat, AgentWelcome) || !starter || starter.width > group.width
                        || Math.abs(2 * group.y + group.height - welcome.height) > 1) {
                    console.error("Agent welcome layout failed")
                    Qt.quit()
                    return
                }
                starter.clicked({})
                if (!welcome.draft || welcome.draft !== starter.text) {
                    console.error("Agent starter failed")
                    Qt.quit()
                    return
                }
                Services.MachineAgent.startTurn(welcome.draft, Date.now())
                Services.MachineAgent.take({ type: "status", working: true })
                const overview = findItem(files, ChezmoiOverview)
                const actions = findItem(overview, IslandCommandRow).parent
                actions.forceLayout()
                const banner = findItem(overview, ChezmoiBanner)
                if (!banner?.matches || banner.managed !== 1 || !isFinite(banner.checkedAt.getTime())
                        || banner.height < StylePopover.listRowHeight || banner.height > 72 || findItem(banner, ThemedIcon)
                        || banner.x !== actions.x || banner.width !== actions.width
                        || banner.y !== StyleIsland.fillPaddingTop
                        || actions.y - banner.y - banner.height !== StyleIsland.dockGap || findItem(overview, PanelStatus)) {
                    console.error("Chezmoi banner failed", banner?.height, actions.y)
                    Qt.quit()
                    return
                }
                const rows = actions.visibleChildren
                if (rows.length !== 3 || rows.some(row => row.height !== banner.height)
                        || actions.mapToItem(files, 0, actions.height).y !== files.height - StyleIsland.pagePaddingBottom
                        || overview.appSummary !== "Vim" || overview.onlineHint !== "Your saved copy has local edits") {
                    console.error("Chezmoi action spacing failed")
                    Qt.quit()
                    return
                }
                rows[2].activated()
                if (files.detail !== "connection") {
                    console.error("Chezmoi connection settings missing")
                    Qt.quit()
                    return
                }
                files.detail = ""
                files.snapshot = { state: "ready", managed: 2, changed: 1, groups: [
                    { name: "Zsh", files: 1, changed: 1 }, { name: "Vim", files: 1, changed: 0 }
                ] }
                if (banner.matches || banner.changed !== 1) {
                    console.error("Chezmoi banner still shows a match")
                    Qt.quit()
                    return
                }
                files.detail = "coverage"
                break
            }
            case 2: {
                if (findItem(chat, AgentWelcome) || !findItem(chat, AgentTurn) || chat.implicitHeight !== chatHeight) {
                    console.error("Agent changed height on first turn", chatHeight, chat.implicitHeight)
                    Qt.quit()
                    return
                }
                const agentHeader = findItem(chat, PopoverHeader)
                const activity = findItem(chat, AgentActivity)
                const dots = activity && findItem(activity, AgentDots)
                if (findItem(agentHeader, AgentDots) || !dots || dots.implicitWidth <= 0 || !dots.bouncing || dots.running) {
                    console.error("Agent activity must be in the conversation and pause on an inactive page")
                    Qt.quit()
                    return
                }
                Services.MachineAgent.take({ type: "status", working: false })
                if (findItem(chat, AgentActivity)) {
                    console.error("Agent activity still visible after work ended")
                    Qt.quit()
                    return
                }
                const agent = Services.MachineAgent
                agent.take({ type: "text", delta: "Check" })
                agent.take({ type: "text", delta: "ing" })
                if (agent.liveReply !== "Checking") {
                    console.error("Gemini stream was split")
                    Qt.quit()
                    return
                }
                agent.take({ type: "cleared" })
                if (!chat.empty || agent.livePrompt || agent.liveReply || agent.liveParts.length || agent.queued) {
                    console.error("Agent context remained after clearing")
                    Qt.quit()
                    return
                }
                const coverage = findItem(files, ChezmoiCoverage)
                const appsList = findItem(coverage, ListView)
                if (coverage.shownGroups.length !== 1 || coverage.shownGroups[0].name !== "Zsh"
                        || appsList.x !== StylePopover.contentPaddingH) {
                    console.error("Chezmoi review failed")
                    Qt.quit()
                    return
                }
                coverage.showAll = true
                break
            }
            case 3:
                if (findItem(files, ChezmoiCoverage).shownGroups.length !== 2) {
                    console.error("Chezmoi settings missing")
                    Qt.quit()
                    return
                }
                files.detail = "online"
                sound.tab = sound.appsTab
                break
            default:
                console.log("Panel geometry passed")
                Qt.quit()
            }
        }
    }
}
