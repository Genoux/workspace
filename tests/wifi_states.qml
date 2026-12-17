import QtQuick
import Quickshell
import qs.bar.widgets
import qs.components
import qs.services as Services

ShellRoot {
    NetworkPopover { id: panel; embedded: true; active: true }

    Timer {
        interval: 40
        running: true
        repeat: true
        property int step: 0

        function message(item, text) {
            if (item instanceof PopoverMessage && item.visible && item.text === text)
                return true
            return Array.from(item.children).some(child => message(child, text))
        }

        function expect(condition, description) {
            if (!condition)
                throw new Error(description)
        }

        onTriggered: {
            const wifi = Services.WifiState
            try {
                switch (step) {
                case 0:
                    if (!wifi.loaded)
                        return
                    expect(wifi.openCount === 2, "Missing scan results")
                    wifi.activate(wifi.openNetworks[0])
                    break
                case 1:
                    if (wifi.busyPath)
                        return
                    expect(wifi.errorPath === "/open" && wifi.errorText === "Could not connect",
                        "A poll lost the pending connection")
                    wifi.scan()
                    break
                case 2:
                    if (!wifi.errorText)
                        return
                    expect(message(panel, "Could not scan for networks"), "Scan failure hidden")
                    wifi.activate(wifi.openNetworks[1])
                    wifi.passphraseDraft = "temporary"
                    expect(wifi.passphrasePath === "/locked", "Missing join field")
                    panel.active = false
                    expect(!wifi.passphraseDraft && !wifi.detailed, "Dismissal kept the draft or polling")
                    panel.active = true
                    wifi.setPowered(false)
                    break
                case 3:
                    if (wifi.available)
                        return
                    expect(!wifi.powered && !wifi.openCount && !wifi.interfaceName, "Stale adapter state")
                    expect(message(panel, "Wi-Fi status unavailable"), "Failed query reported a missing adapter")
                    wifi.refresh()
                    break
                case 4:
                    if (!message(panel, "No Wi-Fi adapter"))
                        return
                    console.log("Wi-Fi states passed")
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
