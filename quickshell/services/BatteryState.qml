pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: !!device && device.isLaptopBattery && device.isPresent
                                    && Number.isFinite(device.percentage)
                                    && device.percentage >= 0 && device.percentage <= 1
    readonly property int percentage: present ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: present && device.state === UPowerDeviceState.Charging
    readonly property bool discharging: present && (device.state === UPowerDeviceState.Discharging
                                                    || device.state === UPowerDeviceState.Empty)
    readonly property int lowThreshold: 20
    readonly property int criticalThreshold: 10
    readonly property bool low: discharging && percentage <= lowThreshold
    readonly property bool critical: low && percentage <= criticalThreshold

    // The resting island carries no battery, so these are the only warning.
    // Critical urgency is what gets through do-not-disturb.
    function warn(urgency, body) {
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", urgency, "-i", "battery-caution-symbolic", `Battery at ${percentage}%`, body])
    }

    function checkLevel() {
        if (critical)
            warn("critical", "Plug in now.")
        else if (low)
            warn("normal", "Plug in soon.")
    }

    onLowChanged: if (low) Qt.callLater(checkLevel)
    onCriticalChanged: if (critical) Qt.callLater(checkLevel)
}
