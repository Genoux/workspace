import QtQuick
import qs
import qs.components
import qs.config

PopoverPanel {
    id: root

    property int displayYear: todayYear
    property int displayMonth: todayMonth

    // Debounces scroll-to-navigate so one trackpad swipe (many wheel deltas)
    // moves a single month instead of flying through several.
    property bool wheelLocked: false

    readonly property int cellSize: StylePopover.calendarCellSize
    readonly property int calendarWidth: StylePopover.calendarWidth
    readonly property int padH: StylePopover.calendarPaddingH

    onActiveChanged: {
        if (active) {
            today = new Date()
            displayYear = today.getFullYear()
            displayMonth = today.getMonth() + 1
        }
    }

    function daysInMonth(year, month) {
        return new Date(year, month, 0).getDate()
    }

    // Returns 0=Mon … 6=Sun offset for the first day of the month
    function firstWeekdayOffset(year, month) {
        const raw = new Date(year, month - 1, 1).getDay()
        return (raw + 6) % 7
    }

    // Build a 42-entry array of {day, currentMonth} for the 6-week grid
    function buildGrid(year, month) {
        const offset = firstWeekdayOffset(year, month)
        const days = daysInMonth(year, month)
        const prevDays = daysInMonth(year, month === 1 ? 12 : month - 1)
        const cells = []
        for (let i = offset - 1; i >= 0; i--)
            cells.push({ day: prevDays - i, currentMonth: false })
        for (let d = 1; d <= days; d++)
            cells.push({ day: d, currentMonth: true })
        let next = 1
        while (cells.length < 42)
            cells.push({ day: next++, currentMonth: false })
        return cells
    }

    readonly property var gridCells: buildGrid(displayYear, displayMonth)

    property var today: new Date()
    readonly property int todayYear: today.getFullYear()
    readonly property int todayMonth: today.getMonth() + 1
    readonly property int todayDay: today.getDate()

    readonly property bool viewingCurrentMonth: displayYear === todayYear && displayMonth === todayMonth

    // Day-of-week column headers, Monday-first
    readonly property var dayNames: {
        const loc = Qt.locale()
        const names = []
        for (let i = 1; i <= 7; i++)
            names.push(loc.dayName(i, Locale.ShortFormat).slice(0, 2))
        return names
    }

    function navigatePrev() {
        if (root.displayMonth === 1) {
            root.displayMonth = 12
            root.displayYear -= 1
        } else {
            root.displayMonth -= 1
        }
    }

    function navigateNext() {
        if (root.displayMonth === 12) {
            root.displayMonth = 1
            root.displayYear += 1
        } else {
            root.displayMonth += 1
        }
    }

    function jumpToToday() {
        if (root.viewingCurrentMonth)
            return
        root.displayYear = root.todayYear
        root.displayMonth = root.todayMonth
    }

    Column {
        // Explicit width so PopoverPanel's implicitWidth is stable at build
        // time rather than waiting on childrenRect of unloaded positioners.
        width: root.calendarWidth
        spacing: 0

        // Hero row: today's full date is the glanceable anchor, so it gets the
        // largest type here. The Today button sits opposite it, out of the way of
        // the centered month title below.
        PopoverHeader {
            width: root.calendarWidth
            implicitWidth: root.calendarWidth
            title: {
                const loc = Qt.locale()
                return root.today.toLocaleDateString(loc, root.viewingCurrentMonth ? "dddd, MMMM d" : "ddd, MMM d")
            }

            FilledButton {
                visible: !root.viewingCurrentMonth
                width: visible ? implicitWidth : 0
                text: "Today"
                onClicked: root.jumpToToday()
            }

        }

        // The month and its grid sit as far below the separator as they sit
        // from the sides and the bottom. In the island the dock's own gap
        // already supplies part of the bottom.
        Column {
            width: root.calendarWidth
            topPadding: root.padH
            bottomPadding: root.padH - (root.embedded ? StyleIsland.dockGap : 0)
            spacing: 0

            Item {
                width: root.calendarWidth
                height: StylePopover.calendarNavHeight

                readonly property int navMargin: root.padH + (root.cellSize - StyleControl.iconButtonLargeSize) / 2

                CalendarNavButton {
                    Accessible.name: "Previous month"
                    anchors.left: parent.left
                    anchors.leftMargin: parent.navMargin
                    iconSource: IconRegistry.shellIcon("chevron-left")
                    onClicked: root.navigatePrev()
                }

                Text {
                    anchors.centerIn: parent
                    text: Qt.locale().standaloneMonthName(root.displayMonth - 1) + " " + root.displayYear
                    color: Colors.base05
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StyleTokens.fontSizeLg
                    font.weight: Font.DemiBold
                }

                CalendarNavButton {
                    Accessible.name: "Next month"
                    anchors.right: parent.right
                    anchors.rightMargin: parent.navMargin
                    iconSource: IconRegistry.shellIcon("chevron-right")
                    onClicked: root.navigateNext()
                }

            }

            Item {
                width: root.calendarWidth
                height: StylePopover.calendarWeekdayRowHeight + root.cellSize * 6
                clip: true

                Column {
                    width: parent.width
                    spacing: 0

                    Row {
                        x: root.padH

                        Repeater {
                            model: root.dayNames

                            EyebrowLabel {
                                required property var modelData

                                width: root.cellSize
                                height: StylePopover.calendarWeekdayRowHeight
                                text: modelData
                                font.pixelSize: StylePopover.rowDetailSize
                                horizontalAlignment: Text.AlignHCenter
                            }

                        }

                    }

                    Item {
                        x: root.padH
                        implicitWidth: dayGrid.implicitWidth
                        implicitHeight: dayGrid.implicitHeight
                        width: implicitWidth
                        height: implicitHeight

                        SlidingHighlight {
                            run: dayGrid
                            radius: StyleControl.chipRadius
                        }

                        Grid {
                            id: dayGrid
                            columns: 7

                            Repeater {
                                model: root.gridCells.length

                                Item {
                                    id: dayCell

                                    required property int index

                                    readonly property var cell: root.gridCells[index]
                                    // Today already carries an accent fill, so it is not a peer
                                    // the travelling highlight should claim.
                                    readonly property bool hovered: cellHover.containsMouse && !isToday

                                    readonly property bool isToday: root.viewingCurrentMonth && cell.currentMonth && cell.day === root.todayDay

                                    width: root.cellSize
                                    height: root.cellSize

                                    Rectangle {
                                        anchors.centerIn: parent
                                        visible: dayCell.isToday
                                        width: StylePopover.calendarDayCircle
                                        height: StylePopover.calendarDayCircle
                                        radius: StyleControl.chipRadius
                                        color: StyleControl.selectionFill
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: dayCell.cell.day
                                        color: dayCell.isToday ? StyleControl.selectionContent : Colors.base05
                                        opacity: dayCell.cell.currentMonth ? 1 : StylePopover.calendarOtherMonthOpacity
                                        font.family: StyleTokens.fontSans
                                        font.pixelSize: StylePopover.rowTitleSize
                                        font.features: ({ "tnum": 1 })
                                        font.weight: dayCell.isToday ? Font.DemiBold : Font.Normal
                                        horizontalAlignment: Text.AlignHCenter
                                    }

                                    MouseArea {
                                        id: cellHover

                                        anchors.fill: parent
                                        hoverEnabled: true
                                    }

                                }
                            }
                        }
                    }

                }

                // Wheel-only overlay: NoButton + hover disabled lets day-cell hover
                // pass through underneath while still catching scroll.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        if (root.wheelLocked)
                            return
                        if (wheel.angleDelta.y < 0)
                            root.navigateNext()
                        else if (wheel.angleDelta.y > 0)
                            root.navigatePrev()
                        root.wheelLocked = true
                        wheelUnlockTimer.restart()
                    }
                }

            }
        }

    }

    Timer {
        id: wheelUnlockTimer

        interval: StylePopover.calendarWheelDebounce
        onTriggered: root.wheelLocked = false
    }

}
