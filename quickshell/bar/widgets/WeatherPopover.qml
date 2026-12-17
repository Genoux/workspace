import QtQuick
import Quickshell
import qs
import qs.components
import qs.config
import qs.services

PopoverPanel {
    id: root

    readonly property int forecastIconSize: StyleControl.iconSizeMd
    readonly property int popoverWidth: StylePopover.panelWidth
    readonly property int padH: StylePopover.headerInset
    readonly property int forecastRowCount: WeatherState.forecastDayCount
    readonly property int popoverContentHeight: header.implicitHeight + StylePopover.weatherHeroHeight
        + StylePopover.weatherStatsHeight + StylePopover.separatorHeight
        + StylePopover.contentPaddingV + forecastRowCount * StylePopover.forecastRowHeight
        + (embedded ? 0 : StylePopover.contentPaddingV)

    readonly property int dayLabelWidth: Math.ceil(dayMetrics.advanceWidth)
    readonly property int columnGap: StyleTokens.space8
    readonly property int tempLabelWidth: Math.ceil(tempMetrics.advanceWidth)

    TextMetrics {
        id: dayMetrics
        text: "Today"
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowTitleSize
        font.weight: Font.DemiBold
    }

    TextMetrics {
        id: tempMetrics
        text: "-88°"
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowTitleSize
        font.features: ({ "tnum": 1 })
    }

    readonly property int trackLeft: padH + dayLabelWidth + columnGap + forecastIconSize + columnGap + tempLabelWidth + columnGap
    readonly property int trackRight: popoverWidth - padH - tempLabelWidth - columnGap
    readonly property int trackWidth: Math.max(0, trackRight - trackLeft)
    readonly property int minLabelX: trackLeft - columnGap - tempLabelWidth

    SystemClock {
        id: dateClock
        precision: SystemClock.Minutes
    }

    readonly property string todayDate: Qt.formatDate(dateClock.date, "yyyy-MM-dd")
    readonly property var todayForecast: WeatherState.forecast.find(day => day.date === root.todayDate) ?? null
    readonly property string todayHighLow: todayForecast
        ? "H " + degreeLabel(todayForecast.maxTemp) + "   L " + degreeLabel(todayForecast.minTemp)
        : ""

    function shortDayLabel(dateStr) {
        if (!dateStr)
            return ""
        if (dateStr === root.todayDate)
            return "Today"
        const d = new Date(dateStr + "T12:00:00")
        return d.toLocaleDateString(Qt.locale(), "ddd")
    }

    // Whole degrees only — the unit is stated once in the hero, so repeating
    // "°C" on every bound just crowds the row.
    function degreeLabel(value) {
        if (value === null || value === undefined || isNaN(value))
            return "--°"
        return Math.round(value) + "°"
    }

    readonly property real weekMin: {
        let m = Infinity
        for (let i = 0; i < WeatherState.forecast.length; i++) {
            const v = WeatherState.forecast[i].minTemp
            if (v !== null && v !== undefined && !isNaN(v))
                m = Math.min(m, v)
        }
        return isFinite(m) ? m : NaN
    }

    readonly property real weekMax: {
        let m = -Infinity
        for (let i = 0; i < WeatherState.forecast.length; i++) {
            const v = WeatherState.forecast[i].maxTemp
            if (v !== null && v !== undefined && !isNaN(v))
                m = Math.max(m, v)
        }
        return isFinite(m) ? m : NaN
    }

    // Normalize a temperature value to [0,1] across the week range.
    // Returns 0 when the range is zero or the value is invalid.
    function normalizeTemp(value) {
        const range = root.weekMax - root.weekMin
        if (!isFinite(range) || range <= 0 || value === null || value === undefined || isNaN(value))
            return 0
        return Math.max(0, Math.min(1, (value - root.weekMin) / range))
    }

    Item {
        width: root.popoverWidth
        height: root.popoverContentHeight
        implicitWidth: width
        implicitHeight: height

        PopoverHeader {
            id: header
            width: parent.width
            title: WeatherState.hasData && WeatherState.failed ? "Saved weather" : WeatherState.locationName || "Weather"

            FilledButton {
                visible: WeatherState.failed
                enabled: !WeatherState.refreshing
                text: WeatherState.refreshing ? "Checking…" : "Try again"
                onClicked: WeatherState.refresh()
            }

            ThemedIcon {
                visible: WeatherState.hasData && !WeatherState.failed
                source: "emoji:" + IconRegistry.weatherEmoji(WeatherState.icon)
                size: StyleTokens.fontSizeXl
            }
        }

        Column {
            anchors.top: header.bottom
            width: root.popoverWidth
            bottomPadding: root.embedded ? 0 : StylePopover.contentPaddingV
            spacing: 0
            visible: WeatherState.hasData

            Item {
                width: parent.width
                height: StylePopover.weatherHeroHeight

                Text {
                    id: current
                    anchors.left: parent.left
                    anchors.leftMargin: root.padH
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width / 2 - root.padH)
                    text: WeatherState.temperature
                    color: Colors.base07
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StylePopover.weatherTemperatureSize
                    font.weight: Font.Light
                    elide: Text.ElideRight
                }

                Column {
                    anchors.left: current.right
                    anchors.leftMargin: StyleTokens.space12
                    anchors.right: parent.right
                    anchors.rightMargin: root.padH
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: StyleTokens.space4

                    Text {
                        width: parent.width
                        text: WeatherState.description
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignRight
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    EyebrowLabel {
                        anchors.right: parent.right
                        visible: text.length > 0
                        text: root.todayHighLow
                        color: Colors.base05
                        font.pixelSize: StylePopover.rowDetailSize
                    }
                }
            }

            Row {
                width: parent.width
                height: StylePopover.weatherStatsHeight

                Repeater {
                    model: [
                        { label: "Feels like", value: WeatherState.feelsLike },
                        { label: "Humidity", value: WeatherState.humidity },
                        { label: "Wind", value: WeatherState.wind }
                    ]

                    Column {
                        id: stat

                        required property var modelData

                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width / 3
                        spacing: StyleTokens.space4

                        EyebrowLabel {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: stat.modelData.label
                            color: Colors.base05
                            font.weight: Font.Normal
                            font.pixelSize: StylePopover.rowDetailSize
                        }

                        Text {
                            width: parent.width
                            text: stat.modelData.value
                            color: Colors.base05
                            font.family: StyleTokens.fontSans
                            font.pixelSize: StylePopover.rowTitleSize
                            font.weight: Font.Medium
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            PopoverSeparator {
                width: parent.width
            }

            Item {
                width: parent.width
                height: StylePopover.contentPaddingV
            }

            PopoverMessage {
                width: parent.width
                height: root.forecastRowCount * StylePopover.forecastRowHeight
                visible: WeatherState.forecast.length === 0
                text: "Forecast unavailable"
            }

            Repeater {
                model: WeatherState.forecast

                Item {
                    id: forecastRow

                    required property var modelData

                    readonly property bool isToday: modelData.date === root.todayDate

                    width: root.popoverWidth
                    height: StylePopover.forecastRowHeight

                    Text {
                        x: root.padH
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.dayLabelWidth
                        text: root.shortDayLabel(forecastRow.modelData.date)
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: forecastRow.isToday ? Font.Medium : Font.Normal
                        elide: Text.ElideRight
                    }

                    ThemedIcon {
                        x: root.padH + root.dayLabelWidth + root.columnGap
                        anchors.verticalCenter: parent.verticalCenter
                        source: "emoji:" + IconRegistry.weatherEmoji(forecastRow.modelData.icon)
                        size: root.forecastIconSize
                    }

                    Text {
                        x: root.minLabelX
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.tempLabelWidth
                        font.features: ({ "tnum": 1 })
                        text: root.degreeLabel(forecastRow.modelData.minTemp)
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        horizontalAlignment: Text.AlignRight
                    }

                    // Track spans the whole forecast range; the fill is this day's slice of it
                    Rectangle {
                        id: barTrack

                        x: root.trackLeft
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.trackWidth
                        height: StylePopover.forecastBarHeight
                        radius: StylePopover.forecastBarRadius
                        color: StylePopover.forecastTrackFill

                        readonly property real fillStart: root.normalizeTemp(forecastRow.modelData.minTemp)
                        readonly property real fillEnd: root.normalizeTemp(forecastRow.modelData.maxTemp)
                        readonly property bool hasRange: forecastRow.modelData.minTemp !== null && forecastRow.modelData.maxTemp !== null

                        Rectangle {
                            x: barTrack.fillStart * barTrack.width
                            width: Math.max(0, (barTrack.fillEnd - barTrack.fillStart) * barTrack.width)
                            height: parent.height
                            radius: parent.radius
                            visible: barTrack.hasRange

                            // Cool-to-warm across the segment: on a base16 palette
                            // cyan and red are the cold and hot slots, so this still
                            // reads correctly whatever matugen generates.
                            gradient: Gradient {
                                orientation: Gradient.Horizontal

                                GradientStop { position: 0; color: Colors.base0C }
                                GradientStop { position: 1; color: Colors.base08 }
                            }

                        }

                        // "You are here" — current temperature on today's row only.
                        // Overhanging the bar on both sides is what makes it read as
                        // sitting on top; no ring is needed to separate it, which
                        // avoids stroking a shape this small.
                        Rectangle {
                            readonly property real marker: root.normalizeTemp(WeatherState.currentTemp)

                            visible: forecastRow.isToday && !isNaN(WeatherState.currentTemp) && barTrack.hasRange
                            x: marker * barTrack.width - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: StylePopover.forecastMarkerWidth
                            height: StylePopover.forecastMarkerHeight
                            radius: width / 2
                            antialiasing: true
                            color: Colors.base05
                        }

                    }

                    Text {
                        x: root.trackRight + root.columnGap
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.tempLabelWidth
                        font.features: ({ "tnum": 1 })
                        text: root.degreeLabel(forecastRow.modelData.maxTemp)
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                    }

                }

            }

        }

        PanelStatus {
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            heading: WeatherState.failed && !WeatherState.refreshing ? "Weather unavailable" : "Checking weather…"
            detail: WeatherState.failed && !WeatherState.refreshing ? "We’ll try again automatically." : ""
            icon: "emoji:" + IconRegistry.weatherEmoji("overcast")
            visible: !WeatherState.hasData
        }
    }
}
