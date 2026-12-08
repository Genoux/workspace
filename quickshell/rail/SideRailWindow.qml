import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.bar.widgets
import qs.components
import qs.config
import qs.services as Services

// The left rail. Reserves its width like a sidebar, so windows move aside.
// Every card opens the bar's own popover beside it; the island is swapped out
// while the rail is on and is not touched.
PanelWindow {
    id: root

    required property var screen

    readonly property var hyprMonitor: Hyprland.monitorFor(screen)
    readonly property int activeId: hyprMonitor?.activeWorkspace?.id ?? 0
    readonly property var player: Services.MediaPlayers.player

    // The card each page opens beside; pages reached from inside another
    // (More's tiles, the media sources) stay where their parent opened.
    readonly property var pageAnchors: ({
        "calendar": clockCard,
        "notifications": notificationCard,
    })

    function workspaceById(id) {
        return Hyprland.workspaces.values.find(workspace => workspace.id === id) ?? null
    }

    function isShown(pageId) {
        return panelPopover.open && railPanel.pageId === pageId
    }

    // The same page again closes it, like pressing a tab twice.
    function openPage(pageId) {
        if (isShown(pageId)) {
            panelPopover.open = false
            return
        }

        railPanel.pageId = pageId
        panelPopover.anchorItem = pageAnchors[pageId] ?? statusCard
        if (panelPopover.open)
            panelPopover.resolveCenterX()
        else
            panelPopover.open = true
    }

    Connections {
        target: Services.SideRail

        function onPageRequested(pageId) {
            root.openPage(pageId)
        }
    }

    // Slides in from the screen's edge when built, and back out before the
    // island is built in its place. One animation both ways, as the island's
    // (Island.slide).
    property real slideOffset: -StyleRail.width

    function slide(leaving) {
        edgeSlide.stop()
        edgeSlide.to = leaving ? -StyleRail.width : 0
        edgeSlide.easing.type = leaving ? StyleTokens.easeExit : StyleTokens.easeStandard
        edgeSlide.start()
    }

    Component.onCompleted: slide(false)

    Connections {
        target: Services.SideRail

        function onVisibleChanged() {
            if (!Services.SideRail.visible)
                panelPopover.open = false
            root.slide(!Services.SideRail.visible)
        }
    }

    NumberAnimation {
        id: edgeSlide

        target: root
        property: "slideOffset"
        duration: StyleIsland.arrivalDuration
        onFinished: {
            if (!Services.SideRail.visible)
                Services.SideRail.departed("rail")
        }
    }

    screen: root.screen
    color: StyleTokens.transparent
    implicitWidth: StyleRail.width
    exclusionMode: ExclusionMode.Normal
    // Held for as long as the rail is built, so the windows move once, at the
    // handoff, by Hyprland's own window animation. Following the cards frame
    // by frame resized every window a dozen times, and apps that redraw
    // slowly showed the blur behind them between frames.
    exclusiveZone: StyleRail.width

    anchors.left: true
    anchors.top: true
    anchors.bottom: true

    WlrLayershell.namespace: "quickshell-rail"
    WlrLayershell.layer: WlrLayer.Top

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Qt counts `h` from 1 to 12 only when the same format string carries AP,
    // so the two are formatted together and split for their own type.
    readonly property var clockParts: Qt.formatDateTime(clock.date, "h:mm AP").split(" ")

    component RailCard: GlassSurface {
        property bool pressable: false
        property bool lit: false

        signal clicked()

        restOpacity: StyleOverlay.railOpacity
        Layout.fillWidth: true
        radius: StyleRail.cardRadius

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: parent.lit ? StyleRail.wellFill : StyleTokens.transparent

            Behavior on color {
                ColorAnimation {
                    duration: StyleTokens.motionFeedbackDuration
                    easing.type: StyleTokens.easeFade
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: parent.pressable
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component StatusButton: Button {
        required property string pageId

        interactive: true
        active: root.isShown(pageId)
        onClicked: root.openPage(pageId)
    }

    // The rail is inside the panel's focus grab, so a click on its bare strip
    // never clears the grab; it dismisses here instead.
    MouseArea {
        anchors.fill: parent
        onPressed: panelPopover.open = false
    }

    BarPopover {
        id: panelPopover

        barWindow: root
        anchorItem: statusCard
        beside: true
        acceptsKeyboard: railPanel.wantsKeyboard

        RailPanel {
            id: railPanel

            active: panelPopover.open
            onCloseRequested: panelPopover.open = false
            onCloseNowRequested: panelPopover.dismissNow()
        }
    }

    // The compositor blurs what is behind each card, as it does for every
    // surface but the island.
    BackgroundEffect.blurRegion: Region {
        RailCardBlur { column: cardColumn; card: clockCard }
        RailCardBlur { column: cardColumn; card: workspaceCard }
        RailCardBlur { column: cardColumn; card: mediaCard }
        RailCardBlur { column: cardColumn; card: notificationCard }
        RailCardBlur { column: cardColumn; card: statusCard }
    }

    ColumnLayout {
        id: cardColumn

        anchors.fill: parent
        anchors.margins: StyleRail.edgeMargin
        anchors.leftMargin: StyleRail.edgeMargin + root.slideOffset
        anchors.rightMargin: StyleRail.edgeMargin - root.slideOffset
        spacing: StyleRail.cardGap

        RailCard {
            id: clockCard

            pressable: true
            lit: root.isShown("calendar")
            Layout.preferredHeight: StyleRail.dateChipSize + StyleRail.cardPadding * 2
            onClicked: root.openPage("calendar")

            // Placed by its ink, not its line box: the serif's line box carries
            // far more air above its digits than below, so centring the box left
            // the time sitting low against the chip.
            Text {
                id: timeText

                x: StyleRail.cardPadding - timeMetrics.tightBoundingRect.x
                y: Math.round((parent.height - timeMetrics.tightBoundingRect.height) / 2 - baselineOffset - timeMetrics.tightBoundingRect.y)
                text: root.clockParts[0]
                color: Colors.base07
                font.family: StyleTokens.fontDisplay
                font.pixelSize: StyleRail.clockSize
                font.features: ({ "lnum": 1, "tnum": 1 })
            }

            Text {
                id: meridiemText

                anchors.left: timeText.right
                anchors.leftMargin: StyleRail.meridiemGap
                anchors.baseline: timeText.baseline
                text: root.clockParts[1]
                color: Colors.base04
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleTokens.fontSizeXs
                font.weight: Font.Medium
            }

            TextMetrics {
                id: timeMetrics

                font: timeText.font
                text: timeText.text
            }

            // A leaf off a desk calendar, as in Pond: the weekday quiet over the
            // date, square and filling the card's height inside its padding.
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: StyleRail.cardPadding
                anchors.verticalCenter: parent.verticalCenter
                width: StyleRail.dateChipSize
                height: width
                radius: StyleRail.innerRadius
                color: StyleRail.wellFill
                border.width: StyleTokens.borderWidth
                border.color: StyleOverlay.edge

                Column {
                    anchors.centerIn: parent

                    EyebrowLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "ddd")
                        font.pixelSize: StyleTokens.fontSizeXs
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "d")
                        color: Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeLg
                        font.weight: Font.Medium
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
        }

        RailCard {
            id: workspaceCard

            Layout.preferredHeight: workspaceGrid.implicitHeight + StyleRail.cardPadding * 2

            SlidingHighlight {
                run: workspaceGrid
            }

            Grid {
                id: workspaceGrid

                anchors.centerIn: parent
                columns: StyleRail.workspaceColumns
                spacing: StyleRail.workspaceGap

                Repeater {
                    model: StyleRail.workspaceCount

                    Item {
                        id: cell

                        required property int index

                        readonly property int workspaceId: index + 1
                        readonly property var workspace: root.workspaceById(workspaceId)
                        readonly property var windows: Services.WorkspaceApps.windowsOf(workspace)
                        readonly property bool current: workspaceId === root.activeId
                        // The current workspace carries its own fill, so it is
                        // not a peer of the travelling hover fill.
                        readonly property bool hovered: !current && cellArea.containsMouse
                        readonly property real radius: StyleRail.innerRadius

                        width: StyleRail.workspaceCellSize
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: cell.radius
                            color: StyleRail.wellActiveFill
                            opacity: cell.current ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: StyleTokens.motionFeedbackDuration
                                    easing.type: StyleTokens.easeFade
                                }
                            }
                        }

                        IconImage {
                            anchors.centerIn: parent
                            visible: cell.windows.length > 0
                            implicitSize: StyleRail.workspaceIconSize
                            source: visible ? Services.WorkspaceApps.iconFor(cell.windows[0]) : ""
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: cell.windows.length === 0
                            width: StyleRail.workspaceDotSize
                            height: width
                            radius: width / 2
                            color: cell.current ? Colors.base06 : Colors.base04
                        }

                        MouseArea {
                            id: cellArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                panelPopover.open = false
                                ShellActions.switchWorkspace(cell.workspaceId)
                            }
                        }
                    }
                }
            }
        }

        RailCard {
            id: mediaCard

            visible: !!root.player
            // The card already is the player; a click brings its app forward.
            pressable: true
            onClicked: Services.MediaPlayers.focusSource(root.player)
            Layout.preferredHeight: StyleRail.artSize + StyleRail.cardPadding * 2

            RowLayout {
                anchors.fill: parent
                anchors.margins: StyleRail.cardPadding
                spacing: StylePopover.rowGlyphGap

                ArtImage {
                    Layout.preferredWidth: StyleRail.artSize
                    Layout.preferredHeight: StyleRail.artSize
                    radius: StyleRail.innerRadius
                    source: Services.MediaPlayers.artUrl(root.player)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: StylePopover.rowLineGap

                    Text {
                        Layout.fillWidth: true
                        text: root.player ? Services.MediaPlayers.cleanField(root.player.trackTitle) : ""
                        color: Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowTitleSize
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.player ? Services.MediaPlayers.cleanField(root.player.trackArtist) : ""
                        color: Colors.base04
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StylePopover.rowDetailSize
                        elide: Text.ElideRight
                    }
                }

                // The card plays rather than controls: its own click focuses
                // the player, so the island's small visualiser stands in for
                // the transport.
                CavaVisualizer {
                    Layout.alignment: Qt.AlignVCenter
                    active: !!root.player && root.player.isPlaying
                }
            }
        }

        RailCard {
            id: notificationCard

            pressable: true
            lit: root.isShown("notifications")
            Layout.preferredHeight: StyleControl.buttonHeight + StyleRail.cardPadding
            onClicked: root.openPage("notifications")

            Row {
                anchors.left: parent.left
                anchors.leftMargin: StyleRail.cardPadding
                anchors.verticalCenter: parent.verticalCenter
                spacing: StyleTokens.space8

                ThemedIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: IconRegistry.themeIcon(Services.NotificationCenter.doNotDisturb ? "notifications-disabled-symbolic" : "notification-symbolic")
                    size: StyleControl.iconSizeSm
                    tint: Colors.base05
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const count = Services.NotificationCenter.feed.length
                        return count === 0 ? "No notifications" : count === 1 ? "1 notification" : `${count} notifications`
                    }
                    color: Colors.base05
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StyleTokens.fontSizeSm
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: StyleRail.cardPadding
                anchors.verticalCenter: parent.verticalCenter
                visible: Services.NotificationCenter.hasUnseen
                width: StyleNotification.unseenDotSize
                height: width
                radius: width / 2
                color: StyleControl.badgeFill
            }
        }

        Item {
            Layout.fillHeight: true
        }

        RailCard {
            id: statusCard

            Layout.preferredHeight: StyleControl.buttonHeight + StyleRail.cardPadding

            // Spread edge to edge: the first and last glyphs sit on the card's
            // content margin and the rest share the space between evenly.
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: StyleRail.cardPadding - StyleControl.buttonPaddingHorizontal
                anchors.rightMargin: StyleRail.cardPadding - StyleControl.buttonPaddingHorizontal
                spacing: 0

                StatusButton {
                    pageId: "network"
                    iconSource: IconRegistry.networkIcon(Services.Network.iconKey)
                }

                Item { Layout.fillWidth: true }

                StatusButton {
                    pageId: "sound"
                    iconSource: IconRegistry.volumeIcon(Services.AudioState.sinkVolume, Services.AudioState.sinkMuted, Services.AudioState.hasSink)

                    WheelHandler {
                        onWheel: (event) => Services.AudioState.stepSinkVolume(Math.sign(event.angleDelta.y))
                    }
                }

                Item { Layout.fillWidth: true }

                StatusButton {
                    pageId: "bluetooth"
                    iconSource: IconRegistry.bluetoothIcon(true)
                }

                Item { Layout.fillWidth: true }

                StatusButton {
                    pageId: "capture"
                    iconSource: IconRegistry.captureIcon("idle")
                }

                Item { Layout.fillWidth: true }

                StatusButton {
                    pageId: "more"
                    active: ["more", "clipboard", "weather", "system", "updates", "info", "power"].some(page => root.isShown(page))
                    iconSource: IconRegistry.themeIcon("view-more-symbolic")
                }
            }
        }
    }
}
