import QtQuick
import Quickshell
import qs.bar.widgets
import qs.services as Services

ShellRoot {
    readonly property var service: Services.Updates

    Services.FirstUpdateCheck {
        id: first
        online: false
        interval: 80
    }

    UpdatesPopover {
        id: panel
        embedded: true
    }

    Timer {
        interval: 50
        running: true
        repeat: true
        property int step: 0

        function expect(actual, expected) {
            if (actual !== expected)
                throw new Error("Expected " + expected + ", got " + actual)
        }

        onTriggered: {
            try {
                switch (step) {
                case 0:
                    if (!service.check)
                        return
                    expect(first.attempts, 0)
                    expect(panel.detail, "2026.01.01.1 → 2026.01.02.1")
                    expect(panel.notes, "2026.01.02.1\n• audio · restore output")
                    first.online = true
                    break
                case 1:
                    if (!service.firstCheckDone)
                        return
                    service.update()
                    service.update()
                    break
                case 2:
                    if (!service.stage)
                        return
                    expect(panel.headline, "Updating · Step 4 of 12")
                    expect(panel.detail, "Packages")
                    expect(service.progress, 4 / 12)
                    expect(panel.notes, "")
                    service.installing = false
                    panel.displaying = true
                    break
                case 3:
                    if (!service.installing)
                        return
                    expect(panel.detail, "Packages")
                    service.readUnit("ActiveState=failed\nStatusText=Plug in the laptop")
                    expect(panel.headline, "Update stopped")
                    expect(panel.detail, "Plug in the laptop")
                    service.readUnit("ActiveState=inactive")
                    expect(panel.retry, false)
                    expect(service.busy, false)
                    console.log("Update lifecycle passed")
                    Qt.quit()
                }
                step++
            } catch (error) {
                console.error(error)
                Qt.quit()
            }
        }
    }
}
