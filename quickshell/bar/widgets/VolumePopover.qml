import QtQuick
import qs
import qs.components
import qs.config
import qs.services

PopoverPanel {
    id: root

    flushBottom: true

    readonly property int outputTab: 0
    readonly property int inputTab: 1
    readonly property int appsTab: 2

    property int tab: outputTab

    readonly property bool onInput: root.tab === root.inputTab

    // The band always drives something: the mic on the Input tab, and otherwise
    // the default output — which on the Apps tab reads as the master below the
    // per-application levels, the way a mixer is laid out.
    readonly property var bandNode: root.onInput ? AudioState.source : AudioState.sink
    readonly property bool bandAvailable: root.onInput ? AudioState.hasSource : AudioState.hasSink
    readonly property real bandVolume: AudioState.volumeOf(root.bandNode)
    readonly property bool bandMuted: AudioState.mutedOf(root.bandNode)

    readonly property int deviceCount: onInput ? AudioState.inputCount : AudioState.outputCount
    onDeviceCountChanged: if (tab !== appsTab) Qt.callLater(root.revealSelected)
    readonly property int rowSpacing: tab === appsTab ? StylePopover.streamRowSpacing : StylePopover.listRowSpacing
    readonly property int rowPitch: (tab === appsTab ? StylePopover.streamRowHeight
        : StylePopover.listRowHeight) + rowSpacing

    function revealSelected() {
        listColumn.forceLayout()
        if (root.tab !== root.appsTab) {
            for (let index = 0; index < deviceRepeater.count; index++) {
                const item = deviceRepeater.itemAt(index)
                if (item?.visible && item.selected) {
                    list.contentY = Math.max(0, item.y + item.height + root.listEndPadding - list.height)
                    return
                }
            }
        }
        list.contentY = 0
    }

    onActiveChanged: if (active) Qt.callLater(root.revealSelected)

    onTabChanged: {
        Qt.callLater(root.revealSelected)
        listFade.restart()
    }

    onDismissFinished: {
        if (!active)
            root.tab = root.outputTab
    }

    Component.onCompleted: Qt.callLater(root.revealSelected)

    onBandNodeChanged: if (tab !== appsTab) Qt.callLater(root.revealSelected)

    Item {
        implicitWidth: StylePopover.panelWidth
        implicitHeight: content.implicitHeight
        width: implicitWidth
        height: implicitHeight

        Column {
            id: content

            width: parent.width
            spacing: 0

            PopoverHeader {
                width: parent.width
                title: "Sound"
                FilledButton {
                    visible: root.bandAvailable
                    text: root.bandMuted ? "Unmute" : "Mute"
                    onClicked: AudioState.toggleMute(root.bandNode)
                }
            }

            PanelTabs {
                width: parent.width
                inset: root.fillInset
                labels: ["Output", "Input", "Apps"]
                currentIndex: root.tab
                onSegmentSelected: index => root.tab = index
            }

            Item {
                width: parent.width
                readonly property bool empty: root.tab === root.appsTab ? AudioState.streamCount === 0
                    : root.deviceCount === 0
                readonly property int visibleRows: root.tab === root.appsTab
                    ? StylePopover.soundVisibleStreams : StylePopover.soundVisibleRows
                readonly property int maxBody: visibleRows * root.rowPitch - root.rowSpacing
                    + root.listStartPadding + root.listEndPadding
                implicitHeight: empty ? StylePopover.emptyStateHeight : Math.min(listColumn.implicitHeight, maxBody)
                height: implicitHeight

                PopoverMessage {
                    width: parent.width
                    height: StylePopover.emptyStateHeight
                    visible: parent.empty
                    text: root.tab === root.appsTab ? "Apps appear here when they play audio"
                        : (root.onInput ? "No input devices" : "No output devices")
                }

                PanelFlickable {
                    id: list

                    anchors.fill: parent
                    onHeightChanged: Qt.callLater(root.revealSelected)
                    contentHeight: listColumn.implicitHeight

                    // The rows change in place when a tab is picked, so the new
                    // list fades in over them instead of snapping.
                    NumberAnimation on opacity {
                        id: listFade

                        from: 0
                        to: 1
                        duration: StyleIsland.resizeDuration
                        easing.type: StyleTokens.easeFade
                    }

                    SlidingHighlight {
                        run: listColumn
                    }

                    Column {
                        id: listColumn

                        width: list.width
                        topPadding: root.listStartPadding
                        bottomPadding: root.listEndPadding
                        spacing: root.rowSpacing

                        Repeater {
                            id: deviceRepeater

                            model: AudioState.nodes

                            AudioDeviceRow {
                                required property var modelData

                                x: root.fillInset
                                width: listColumn.width - root.fillInset * 2
                                node: modelData
                                visible: root.onInput
                                    ? AudioState.isInput(modelData)
                                    : (root.tab === root.outputTab && AudioState.isOutput(modelData))
                                selected: root.onInput
                                    ? AudioState.isDefaultInput(modelData)
                                    : AudioState.isDefaultOutput(modelData)
                                onActivated: {
                                    if (root.onInput)
                                        AudioState.selectInput(modelData)
                                    else
                                        AudioState.selectOutput(modelData)
                                }
                            }
                        }

                        Repeater {
                            model: AudioState.nodes

                            AudioStreamRow {
                                required property var modelData

                                x: root.fillInset
                                width: listColumn.width - root.fillInset * 2
                                node: modelData
                                visible: root.tab === root.appsTab && AudioState.isPlaybackStream(modelData)
                            }
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: StyleControl.levelBarHeight + (root.embedded ? 0 : root.listEndPadding)

                LevelBar {
                    x: root.fillInset
                    width: parent.width - x * 2
                    available: root.bandAvailable
                    label: root.onInput ? "Microphone" : root.tab === root.appsTab ? "Output volume" : "Volume"
                    value: root.bandVolume
                    muted: root.bandMuted
                    onMoved: level => AudioState.setVolume(root.bandNode, level)
                    onMuteRequested: AudioState.toggleMute(root.bandNode)
                }
            }
        }
    }
}
