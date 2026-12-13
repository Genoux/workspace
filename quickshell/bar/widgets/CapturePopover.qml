import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

// Two subjects — what to shoot, what to record — so they segment rather than
// stacking into one scroll.
PopoverPanel {
    id: root

    readonly property int popoverWidth: StylePopover.panelWidth
    readonly property int shotTab: 0
    readonly property int recordTab: 1
    readonly property int tileWidth: Math.floor((popoverWidth - 2 * fillInset - 2 * bandGap) / 3)

    // A live session opens on its controls; otherwise the panel opens on Shot.
    readonly property int restingTab: Services.CaptureState.recording ? recordTab : shotTab
    property int tab: restingTab

    readonly property var shotEntries: [
        { "label": "Region", "icon": "shot-region", "mode": "region" },
        { "label": "Window", "icon": "shot-window", "mode": "window" },
        { "label": "Screen", "icon": "shot-screen", "mode": "output" }
    ]
    // Audio rides in the tile row rather than a row of its own beneath it, so
    // both tabs are exactly one row tall and neither pads out to match the
    // other. It states its value with the glyph, like the mute button does.
    readonly property var recordEntries: [
        { "label": "Region", "icon": "record-region", "mode": "region" },
        { "label": "Screen", "icon": "record-screen", "mode": "fullscreen" },
        { "label": "Audio", "icon": "", "mode": "" }
    ]

    signal dismissRequested()

    onDismissFinished: {
        if (!active)
            tab = restingTab
    }
    onRestingTabChanged: {
        if (!active)
            tab = restingTab
    }

    // A session that ends while the panel is open would swap the record tiles
    // in under the pointer, and a click aimed at Pause would land on Screen
    // and start a new recording. Closing is the only safe answer.
    Connections {
        target: Services.CaptureState

        function onRecordingChanged() {
            if (!Services.CaptureState.recording && root.active)
                root.dismissRequested()
        }
    }

    Item {
        implicitWidth: root.popoverWidth
        implicitHeight: content.implicitHeight
        width: implicitWidth
        height: implicitHeight

        Column {
            id: content

            width: parent.width
            spacing: 0

            PopoverHeader {
                width: parent.width
                title: "Capture"

                Row {
                    spacing: StyleTokens.space4

                    // States its value with the label, like the audio tile
                    // states its own with the glyph. Grows leftward, so the
                    // folder button never moves under the pointer.
                    FilledButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSource: IconRegistry.captureIcon("delay")
                        Accessible.name: "Capture delay"
                        text: Services.CaptureState.delaySeconds > 0
                            ? Services.CaptureState.delaySeconds + "s"
                            : ""
                        active: Services.CaptureState.delaySeconds > 0
                        onClicked: Services.CaptureState.cycleDelay()
                    }

                    FilledButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSource: IconRegistry.captureIcon("folder")
                        Accessible.name: "Open captures"
                        onClicked: {
                            Services.CaptureState.openFolder()
                            root.dismissRequested()
                        }
                    }
                }
            }

            PanelTabs {
                width: parent.width
                inset: root.fillInset
                labels: ["Screenshot", "Record"]
                currentIndex: root.tab
                onSegmentSelected: index => root.tab = index
            }

            // Fixed height, per the segments rule: a bar popover grows upward,
            // so a content-fit body would move the segments themselves on every
            // switch and the next click would land on a different tab.
            Item {
                width: parent.width
                height: root.listStartPadding + StylePopover.captureTileHeight + (root.embedded ? 0 : StylePopover.contentPaddingV)

                Row {
                    id: shotTileRow

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: root.listStartPadding
                    visible: root.tab === root.shotTab
                    spacing: root.bandGap

                    Repeater {
                        model: root.shotEntries

                        PopoverTile {
                            required property var modelData

                            width: root.tileWidth
                            label: modelData.label
                            iconSource: IconRegistry.captureIcon(modelData.icon)
                            onActivated: {
                                Services.CaptureState.shoot(modelData.mode)
                                root.dismissRequested()
                            }
                        }
                    }
                }

                Row {
                    id: recordTileRow

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: root.listStartPadding
                    visible: root.tab === root.recordTab && !Services.CaptureState.recording
                    spacing: root.bandGap

                    Repeater {
                        model: root.recordEntries

                        PopoverTile {
                            required property var modelData

                            readonly property bool isAudio: modelData.mode.length === 0

                            width: root.tileWidth
                            label: modelData.label
                            iconSource: IconRegistry.captureIcon(isAudio
                                ? (Services.CaptureState.audioEnabled ? "audio-on" : "audio-off")
                                : modelData.icon)
                            active: isAudio && Services.CaptureState.audioEnabled
                            onActivated: {
                                if (isAudio) {
                                    Services.CaptureState.audioEnabled = !Services.CaptureState.audioEnabled
                                    return
                                }
                                Services.CaptureState.record(modelData.mode)
                                root.dismissRequested()
                            }
                        }
                    }
                }

                // The Record tab becomes the session while one runs: the same
                // three columns as the tiles it replaces, so the panel keeps
                // its shape and only the contents change. The first column is
                // read-out, not an action, so it carries no hover and the
                // travelling fill skips it.
                Row {
                    id: sessionRow

                    readonly property bool paused: Services.CaptureState.recordingPaused

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: root.listStartPadding
                    visible: root.tab === root.recordTab && Services.CaptureState.recording
                    spacing: root.bandGap

                    Rectangle {
                        width: root.tileWidth
                        height: StylePopover.captureTileHeight
                        radius: StyleTokens.radiusMd
                        color: StyleTokens.alphaLight

                        Column {
                            anchors.centerIn: parent
                            spacing: StyleTokens.space8

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Services.CaptureState.formatDuration(Services.CaptureState.recordingSeconds)
                                color: sessionRow.paused ? Colors.base04 : Colors.base06
                                font.family: StyleTokens.fontMono
                                font.pixelSize: StyleTokens.fontSizeLg
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: StyleTokens.space4

                                RecordingDot {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: StyleTokens.space6
                                    implicitHeight: StyleTokens.space6
                                    paused: sessionRow.paused
                                }

                                Text {
                                    text: sessionRow.paused ? "Paused" : "Recording"
                                    color: Colors.base04
                                    font.family: StyleTokens.fontSans
                                    font.pixelSize: StylePopover.rowDetailSize
                                }
                            }
                        }
                    }

                    PopoverTile {
                        width: root.tileWidth
                        label: sessionRow.paused ? "Resume" : "Pause"
                        iconSource: IconRegistry.captureIcon(sessionRow.paused ? "resume" : "pause")
                        onActivated: Services.CaptureState.togglePause()
                    }

                    // Dismisses: stopping hands the file to the preview card,
                    // which is where attention goes next.
                    PopoverTile {
                        width: root.tileWidth
                        label: "Stop"
                        iconSource: IconRegistry.captureIcon("stop")
                        onActivated: {
                            Services.CaptureState.stopRecording()
                            root.dismissRequested()
                        }
                    }
                }
            }
        }
    }
}
