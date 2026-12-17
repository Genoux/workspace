import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.services as Services

ShellRoot {
    QtObject {
        id: battery
        property bool isLaptopBattery: true
        property bool isPresent: false
        property real percentage: 0.05
        property int state: UPowerDeviceState.Unknown
    }

    Timer {
        running: true
        repeat: true
        interval: 60
        property int step: 0

        onTriggered: {
            const status = Services.BatteryState
            switch (step++) {
            case 0:
                status.device = battery
                if (!status.present && !status.low)
                    return
                break
            case 1:
                battery.isPresent = true
                if (status.present && !status.low)
                    return
                break
            case 2:
                battery.percentage = NaN
                battery.state = UPowerDeviceState.Discharging
                if (!status.present && !status.low)
                    return
                break
            case 3:
                battery.percentage = 0.2
                if (status.low && !status.critical)
                    return
                break
            case 4:
                battery.percentage = 0.1
                if (status.critical)
                    return
                break
            case 5:
                battery.state = UPowerDeviceState.Charging
                if (!status.low && !status.critical && status.charging)
                    return
                break
            case 6:
                battery.state = UPowerDeviceState.Discharging
                if (status.critical)
                    return
                break
            case 7:
                status.device = null
                if (!status.present && !status.low && !status.critical) {
                    console.log("Battery states passed")
                    Qt.quit()
                    return
                }
            }
            console.error("Unexpected battery state at step", step)
            Qt.quit()
        }
    }
}
