import QtQuick
import Quickshell
import qs.island

ShellRoot {
    AgentPage { id: page; active: true }
    Timer {
        interval: 60
        running: true
        repeat: true
        property int step: 0
        property int attempts: 0
        onTriggered: {
            const agent = page.agent
            if (++attempts > 35) {
                console.error("Chat stalled", step, agent.problem)
                Qt.quit()
            } else if (step === 0) {
                agent.selectProvider("codex", "")
                step++
            } else if (step === 1 && !page.showPicker && agent.ask("first question")) {
                if (agent.ask("unexpected queue")) Qt.quit()
                step++
            } else if (step === 2 && agent.turns.count === 1 && agent.turns.get(0).reply === "test reply") {
                if (agent.ask("second question")) step++
            } else if (step === 3 && agent.turns.count === 2 && agent.canClear) {
                agent.clearSession()
                if (agent.turns.count === 0 && !agent.working)
                    console.log("Provider chat passed")
                Qt.quit()
            }
        }
    }
}
