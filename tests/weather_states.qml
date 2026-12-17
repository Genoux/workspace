import QtQuick
import Quickshell
import qs.bar.widgets
import qs.components
import qs.services as Services

ShellRoot {
    WeatherPopover { id: panel; embedded: true; active: true }

    Timer {
        interval: 50
        running: true
        repeat: true
        property int step: 0
        property string initial: ""
        property real panelHeight: 0

        function find(item, type) {
            if (!item.visible)
                return null
            if (item instanceof type)
                return item
            for (const child of item.children) {
                const result = find(child, type)
                if (result)
                    return result
            }
            return null
        }

        onTriggered: {
            const weather = Services.WeatherState
            if (step === 0) {
                panelHeight = panel.height
                if (!weather.hasData && find(panel, PanelStatus)?.heading !== "Checking weather…") {
                    console.error("Failure shown during initial request")
                    Qt.quit()
                    return
                }
                step++
            } else if (step === 1 && !weather.refreshing) {
                const retry = find(panel, FilledButton)
                initial = weather.hasData ? "cache" : "empty"
                if (!weather.failed || !retry?.enabled || weather.hasData && weather.currentTemp !== 0
                    || !weather.hasData && find(panel, PanelStatus)?.heading !== "Weather unavailable") {
                    console.error("Failed response replaced the last report or left no retry")
                    Qt.quit()
                    return
                }
                retry.clicked({})
                step++
            } else if (step === 2 && !weather.refreshing) {
                const broken = 'Elsewhere\n{"current_condition":[{"temp_C":"7"}],"weather":[null]}'
                if (weather.failed || weather.currentTemp !== -4 || weather.forecast[0]?.icon !== "snow"
                    || panel.height !== panelHeight || find(panel, FilledButton)
                    || weather.applyReport(broken) || weather.currentTemp !== -4
                    || weather.applyReport('City\n{"current_condition":[{}]}') || weather.currentTemp !== -4) {
                    console.error("Weather recovery failed")
                    Qt.quit()
                    return
                }
                step++
            } else if (step === 3) {
                console.log("Weather recovered from " + initial)
                Qt.quit()
            }
        }
    }
}
