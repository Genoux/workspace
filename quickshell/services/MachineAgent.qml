pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A socket follows one provider and model. A switch replaces the entire
// transcript with the history of that conversation.
// Events fold into turns as the daemon's src/transcript.ts folds them: change
// one and the other with it. Finished turns sit in `turns`; the one in
// progress lives in the `live*` properties, so streaming a reply updates one
// delegate rather than the whole list.
//
// It connects only when asked (the page opening), not on a timer: with the
// daemon stopped, every retry would log a socket error.
Singleton {
    id: root

    readonly property bool standalone: !socket.connected
    property bool directChat: false
    readonly property bool online: socket.connected || directChat
    property bool working: false
    property string provider: "claude"
    property string modelName: ""
    readonly property string conversationKey: provider + ":" + modelName
    property var access: null
    property var localModels: []
    property bool selectable: false
    property bool switching: false
    property bool choosing: false
    property bool checking: false
    property bool supportsClear: false
    property bool resumable: false
    property bool clearing: false
    property string clearProblem: ""
    readonly property bool canClear: online && (supportsClear || directChat) && !working && !live && !switching && !checking
        && !needsSetup && (turns.count > 0 || resumable)
    property string problem: ""
    readonly property bool needsSetup: ["signedOut", "mismatch", "unavailable"].includes(access?.[provider])
        || (provider === "ollama" && !!access && !localModels.includes(modelName))
    readonly property bool canSend: online && !switching && !clearing && !choosing && !needsSetup && !checking && (!working || (!standalone && provider === "claude"))
    readonly property var providers: ({ claude: "Claude", codex: "Codex", gemini: "Gemini", ollama: "Ollama" })

    function clearSession() {
        if (!canClear || clearing)
            return
        if (directChat) {
            replay([], Date.now())
            problem = ""
            return
        }
        clearing = true
        clearProblem = ""
        send({ type: "clear", provider, model: modelName })
    }

    function refresh() {
        if (selectable && online && !checking) {
            checking = true
            send({type: "providers"})
        }
    }

    function selectProvider(name, model) {
        if (standalone && !working && ["claude", "codex", "gemini"].includes(name)) {
            if (name !== provider)
                replay([], Date.now())
            provider = name
            directChat = true
            problem = ""
            return
        }
        if (!selectable || !online || working || clearing || switching || checking || (name === "ollama" && !localModels.includes(model)))
            return
        switching = true
        problem = ""
        send({type: "select", provider: name, model: model})
    }
    // Set by an agent page while it is on screen. A turn that ends while none
    // is gets a notification, and while one runs unseen the island shows it
    // working beside the pill.
    property bool watched: false
    readonly property ListModel turns: ListModel {}

    property bool live: false
    property string livePrompt: ""
    property var liveParts: []
    property real liveWorkMs: 0
    property string liveReply: ""
    property real liveStartedAt: 0

    readonly property var runningStep: liveParts.find(part => part.kind === "step" && part.state === "running") ?? null
    // What the agent is doing, in the words the page's header shows.
    readonly property string phase: {
        if (!online)
            return "Offline"
        if (switching || checking)
            return "Checking…"
        if (needsSetup)
            return provider === "ollama" || access[provider] === "unavailable" ? "Unavailable" : "Sign in"
        if (!working)
            return "Ready"
        if (runningStep)
            return `Running ${runningStep.name}`
        return liveReply.length > 0 ? "Writing" : "Thinking"
    }

    // A prompt sent while a turn runs waits in the daemon's queue. It may be
    // answered in the running turn (`done` lists its id) or in the next one.
    property var queued: null

    function connect() {
        if (directChat)
            return
        if (!socket.connected)
            socket.connected = true
        else
            refresh()
    }

    function ask(text) {
        const trimmed = text.trim()
        if (!trimmed || !canSend)
            return false

        if (directChat) {
            direct.start(trimmed)
            return true
        }
        send({ type: "prompt", id: uuid(), text: trimmed })
        return true
    }

    function interrupt() {
        if (working && directChat) {
            direct.stopped = true
            direct.signal(15)
        } else if (working) {
            send({ type: "interrupt" })
        }
    }

    function send(message) {
        socket.write(JSON.stringify(message) + "\n")
        socket.flush()
    }

    function uuid() {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, symbol => {
            const nibble = Math.floor(Math.random() * 16)
            return (symbol === "x" ? nibble : (nibble & 0x3) | 0x8).toString(16)
        })
    }

    function startTurn(prompt, now) {
        live = true
        livePrompt = prompt
        liveParts = []
        liveWorkMs = 0
        liveReply = ""
        liveStartedAt = now
    }

    function endWork(now) {
        if (liveWorkMs === 0)
            liveWorkMs = Math.max(1, now - liveStartedAt)
    }

    function keep(turn) {
        turns.append({
            prompt: turn.prompt,
            partsJson: JSON.stringify(turn.parts),
            workMs: turn.workMs,
            reply: turn.reply,
            outcome: turn.state,
            error: turn.error ?? ""
        })
    }

    // Markdown read as one line of a notification.
    function plainText(markdown) {
        return markdown
            .replace(/```[\s\S]*?```/g, " ")
            .replace(/\[([^\]]*)\]\([^)]*\)/g, "$1")
            .replace(/^\s*(?:[-+*]|\d+\.)\s+/gm, "")
            .replace(/[*_`#>]/g, "")
            .replace(/\s+/g, " ")
            .trim()
    }

    // A stopped turn was stopped by its reader, who needs no telling.
    function announce(turn) {
        if (watched || turn.state === "stopped")
            return

        const body = turn.state === "failed" ? `Failed: ${turn.error ?? "unknown error"}` : plainText(turn.reply)
        announcer.exec(["notify-send", "--app-name=Agent", "--icon=sparkle-symbolic", "--action=default=Open", "--wait", turn.prompt, body.slice(0, root.announceLength)])
    }

    function finishTurn(event, now) {
        endWork(now)
        const turn = {
            prompt: livePrompt,
            parts: liveParts.map(part => part.kind === "step" && part.state === "running" ? Object.assign({}, part, { state: event.ok ? "done" : "failed" }) : part),
            workMs: liveWorkMs,
            reply: liveReply,
            state: event.stopped ? "stopped" : event.ok ? "done" : "failed",
            error: event.error
        }
        keep(turn)
        announce(turn)
        live = false
        const waiting = queued
        queued = null
        if (!waiting)
            return

        if (event.promptIds.includes(waiting.id))
            turns.setProperty(turns.count - 1, "prompt", `${turns.get(turns.count - 1).prompt}\n\n${waiting.text}`)
        else
            startTurn(waiting.text, now)
    }

    function replay(history, now) {
        turns.clear()
        live = false
        liveParts = []
        livePrompt = ""
        liveReply = ""
        liveWorkMs = 0
        queued = null
        for (const turn of history) {
            // Older Codex agents joined the progress sentence to the first bold label or list.
            if (provider === "codex")
                turn.reply = turn.reply.replace(/^([^~*\n`]*?[.!?])(?=(?:[-*+] )?\*\*\S[^\n]*?\*\*)/, "$1\n\n")
            if (turn.state !== "working") {
                keep(turn)
                continue
            }
            startTurn(turn.prompt, now - turn.workMs)
            liveParts = turn.parts
            liveWorkMs = turn.workMs
            liveReply = turn.reply
        }
    }

    function take(event) {
        const now = Date.now()
        switch (event.type) {
        case "selected":
            provider = event.provider
            modelName = event.model
            supportsClear = !!event.supportsClear
            resumable = !!event.resumable
            selectable = true
            switching = false
            problem = ""
            if (!access)
                refresh()
            break
        case "cleared":
            replay([], now)
            resumable = false
            problem = ""
            clearProblem = ""
            clearing = false
            break
        case "clearFailed":
            clearProblem = event.message
            clearing = false
            break
        case "providers":
            localModels = event.localModels ?? []
            access = event.access
            checking = false
            break
        case "error":
        case "selectFailed":
            problem = event.message
            switching = false
            break
        case "status":
            working = event.working
            break
        case "history":
            replay(event.turns, now)
            break
        case "prompt":
            if (live)
                queued = { id: event.id, text: event.text }
            else
                startTurn(event.text, now)
            break
        case "thinking": {
            if (!live)
                break
            const last = liveParts[liveParts.length - 1]
            if (last && last.kind === "thought")
                liveParts = liveParts.slice(0, -1).concat([{ kind: "thought", text: last.text + event.delta }])
            else
                liveParts = liveParts.concat([{ kind: "thought", text: event.delta }])
            break
        }
        case "text":
            if (!live)
                break
            endWork(now)
            // Older Codex agents send whole messages without the paragraph break.
            if (provider === "codex" && liveReply && event.delta && !liveReply.endsWith("\n") && !event.delta.startsWith("\n"))
                liveReply += "\n\n"
            liveReply += event.delta
            break
        case "tool":
            if (live)
                liveParts = liveParts.concat([{ kind: "step", id: event.id, name: event.name, detail: event.detail, input: event.input, output: "", state: "running" }])
            break
        case "toolDone":
            if (live)
                liveParts = liveParts.map(part => part.kind === "step" && part.id === event.id ? Object.assign({}, part, { state: event.ok ? "done" : "failed", output: event.output }) : part)
            break
        case "done":
            if (live)
                finishTurn(event, now)
            break
        }
    }

    readonly property int announceLength: 280

    // notify-send waits for the notification to close and prints the action
    // taken, which is how a click on it reaches back here.
    Process {
        id: announcer

        stdout: SplitParser {
            onRead: action => {
                if (action.trim() === "default")
                    ShellLayout.requestPage("agent")
            }
        }
    }

    Process {
        id: direct

        property bool stopped: false
        property string input: ""
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}

        function start(prompt) {
            let context = ""
            for (let i = root.turns.count - 1; i >= 0; --i) {
                const turn = root.turns.get(i)
                if (turn.outcome !== "done")
                    continue
                const pair = "User: " + turn.prompt + "\nAssistant: " + turn.reply + "\n"
                if (pair.length + context.length > 16000)
                    break
                context = pair + context
            }
            input = context + "User: " + prompt + "\n"
            root.working = true
            root.startTurn(prompt, Date.now())
            stopped = false
            command = [Quickshell.env("HOME") + "/.local/share/dotfiles/bin/system-ai", root.provider, "chat"]
            stdinEnabled = true
            running = true
        }

        onStarted: {
            write(input)
            stdinEnabled = false
            input = ""
        }
        onExited: code => {
            root.working = false
            const ok = !stopped && code === 0 && !!reply.text.trim()
            root.liveReply = ok ? reply.text.trim() : ""
            const error = code === 127 ? "Client missing. Choose Sign in to install it."
                : "No reply. Check the connection or sign in from the provider menu."
            root.finishTurn({ok, stopped, error: ok || stopped ? "" : error}, Date.now())
        }
    }

    Socket {
        id: socket

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/machine-agent.sock`
        parser: SplitParser {
            onRead: line => {
                let event
                try {
                    event = JSON.parse(line)
                } catch (error) {
                    return
                }
                root.take(event)
            }
        }
        onConnectedChanged: {
            if (connected && root.directChat) {
                connected = false
                return
            }
            if (!connected && !root.directChat) {
                root.working = false
                root.checking = false
                root.selectable = false
                root.supportsClear = false
                root.resumable = false
                root.clearing = false
                root.clearProblem = ""
                root.switching = false
                root.access = null
                root.localModels = []
                root.provider = "claude"
                root.modelName = ""
                root.problem = ""
                root.replay([], Date.now())
            }
        }
    }
}
