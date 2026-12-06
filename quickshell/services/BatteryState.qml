pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: device.isLaptopBattery
    readonly property int percentage: Math.round(device.percentage * 100)
    readonly property bool charging: device.state === UPowerDeviceState.Charging
    readonly property int lowThreshold: 20
    readonly property int criticalThreshold: 10
    readonly property bool low: present && !charging && percentage <= lowThreshold
    readonly property bool critical: low && percentage <= criticalThreshold

    // The resting island carries no battery, so these are the only warning.
    // Critical urgency is what gets through do-not-disturb.
    function warn(urgency, body) {
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", urgency, "-i", "battery-caution-symbolic", `Battery at ${percentage}%`, body])
    }

    onLowChanged: {
        if (low && !critical)
            warn("normal", "Plug in soon.")
    }
    onCriticalChanged: {
        if (critical)
            warn("critical", "Plug in now.")
    }
}
