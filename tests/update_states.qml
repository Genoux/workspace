import QtQuick
import Quickshell
import qs.bar.widgets
import qs.services as Services

ShellRoot {
    UpdatesPopover {
        id: panel
        embedded: true
        property bool sawChecking: false
        onHeadlineChanged: {
            if (headline === "Checking for updates…")
                sawChecking = true
        }
    }

    Timer {
        interval: 50
        running: true
        repeat: true
        property int step: 0

        function row(label) {
            return panel.rows.find(item => item.label === label)?.value
        }

        function expect(actual, expected) {
            if (actual !== expected)
                throw new Error("Step " + step + ": expected " + expected + ", got " + actual)
        }

        onTriggered: {
            const service = Services.Updates
            if (service.checking || service.refreshing)
                return
            try {
                switch (step) {
                case 0:
                    if (!service.check)
                        return
                    expect(panel.headline, "Up to date")
                    service.status = { failed_units: { system: [], user: null } }
                    expect(row("Services"), "Unavailable")
                    expect(row("Disk"), "Unavailable")
                    expect(row("Backup"), "Unavailable")
                    service.status = { failed_units: { system: null, user: ["broken.service"] } }
                    expect(row("Services"), "1 failed: broken.service")
                    service.status = { failed_units: { system: [], user: [] },
                        disk: { root_free_bytes: 0 }, last_backup: null }
                    expect(row("Services"), "No failures")
                    expect(row("Disk"), "0 GiB free")
                    expect(row("Backup"), "Never")
                    service.checkNow()
                    break
                case 1:
                    expect(panel.sawChecking, true)
                    expect(panel.headline, "Check failed")
                    expect(row("Services"), "Unavailable")
                    expect(service.workspaceVersion, "Unavailable")
                    service.checkNow()
                    break
                case 2:
                    if (panel.headline !== "Up to date" || service.workspaceVersion !== "recovered")
                        return
                    service.check = null
                    expect(panel.headline, "Not checked yet")
                    service.check = { release_available: false, packages_pending: 0, warning: "Could not check Workspace" }
                    expect(panel.headline, "Check incomplete")
                    expect(row("Check"), "Could not check Workspace")
                    service.check = { release_available: false, packages_pending: 1, warning: "Could not check Workspace" }
                    expect(panel.headline, "Update available")
                    expect(panel.detail, "1 package update")
                    expect(row("Check"), "Could not check Workspace")
                    console.log("Update states passed")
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
