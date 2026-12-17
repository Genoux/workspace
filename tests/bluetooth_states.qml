import QtQuick
import Quickshell
import Quickshell.Bluetooth as Bluez
import qs.rail
import qs.components
import qs.services as Services

ShellRoot {
    RailPanel { id: rail; pageId: "bluetooth"; active: true }

    QtObject {
        id: adapter
        property ListModel devices: ListModel { property var values: [] }
        property bool refuse: true
        property bool enabled: false
        property int state: Bluez.BluetoothAdapterState.Disabled
        property bool discovering: false
        property bool pairable: false
        property int pairableTimeout: 0
        onEnabledChanged: if (refuse && enabled) enabled = false
    }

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

        function expect(text) {
            if (!message(rail.page, text))
                throw new Error("Missing Bluetooth message: " + text)
        }

        onTriggered: {
            const bluetooth = Services.BluetoothState
            try {
                switch (step) {
                case 0:
                    expect("No Bluetooth adapter")
                    bluetooth.adapter = adapter
                    expect("Bluetooth is off")
                    adapter.state = Bluez.BluetoothAdapterState.Blocked
                    expect("Bluetooth is blocked")
                    adapter.state = Bluez.BluetoothAdapterState.Disabled
                    bluetooth.toggleAdapter()
                    expect("Turning on Bluetooth…")
                    bluetooth.toggleAdapter()
                    break
                case 1:
                    if (bluetooth.powerPending)
                        return
                    expect("Could not turn on Bluetooth")
                    adapter.refuse = false
                    bluetooth.toggleAdapter()
                    break
                case 2:
                    if (bluetooth.powerPending)
                        return
                    expect("No devices found")
                    bluetooth.activateDevice({ address: "test", paired: true })
                    break
                case 3:
                    if (bluetooth.busyAddress)
                        return
                    if (bluetooth.errorAddress !== "test" || bluetooth.errorText !== "Could not connect")
                        throw new Error("Missing Bluetooth connection failure")
                    bluetooth.toggleScan()
                    expect("Searching…")
                    rail.pageId = "more"
                    break
                case 4:
                    if (adapter.discovering || adapter.pairable)
                        throw new Error("Leaving Bluetooth kept discovery running")
                    bluetooth.adapter = null
                    console.log("Bluetooth states passed")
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
