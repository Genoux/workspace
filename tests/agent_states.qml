import QtQuick
import Quickshell
import qs.island

ShellRoot {
    AgentPage { id: page; active: true }

    Timer {
        interval: 150
        running: true
        function countText(item, label) {
            if (!item.visible) return 0
            let count = item.text === label ? 1 : 0
            for (const child of item.children)
                count += countText(child, label)
            return count
        }
        onTriggered: {
            if (!page.agent.online && page.showPicker && page.agent.choosing
                && countText(page, "Chat here") === 3
                && countText(page, "Sign in") >= 3
                && countText(page, "Agent offline") === 0)
                console.log("Standalone providers available")
            Qt.quit()
        }
    }
}
