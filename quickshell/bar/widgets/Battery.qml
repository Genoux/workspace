import Quickshell
import QtQuick
import qs
import qs.config
import qs.components
import qs.services as Services

Button {
    readonly property int percentage: Services.BatteryState.percentage

    visible: Services.BatteryState.present
    iconSource: IconRegistry.batteryIcon(percentage, Services.BatteryState.charging)
    text: `${percentage}%`
    fontSize: StyleBar.labelFontSize
    foreground: Services.BatteryState.low ? Colors.base08 : Colors.base05
    interactive: true

    onClicked: ShellActions.launchOrFocus("battop", "battop", "gnome-power-manager")
}
