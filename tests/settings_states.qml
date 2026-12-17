import QtQuick
import Quickshell
import qs.island

ShellRoot {
    ChezmoiPage { id: settings; active: true }

    Timer {
        interval: 50
        running: true
        repeat: true
        property int step: 0

        onTriggered: {
            if (settings.busy || !settings.snapshot)
                return
            if (step < 2) {
                if (settings.snapshot.state !== "error") {
                    console.error("Accepted invalid settings result", step)
                    Qt.quit()
                    return
                }
                step++
                settings.refresh()
            } else if (step === 2) {
                if (!settings.ready || settings.managed || settings.different) {
                    console.error("Missing empty settings state after retry")
                    Qt.quit()
                    return
                }
                step++
                settings.refresh()
            } else {
                if (settings.snapshot.state === "error")
                    console.log("Settings states passed")
                Qt.quit()
            }
        }
    }
}
