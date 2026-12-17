pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.bar.widgets as Widgets
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    property bool active: false

    readonly property var players: Services.MediaPlayers.activePlayers
    readonly property var player: Services.MediaPlayers.player
    readonly property bool playing: !!player && player.isPlaying
    readonly property string title: Services.MediaPlayers.cleanField(player?.trackTitle)
    readonly property string artist: Services.MediaPlayers.cleanField(player?.trackArtist)
    readonly property real length: player?.lengthSupported && Number.isFinite(player.length) ? player.length : 0
    readonly property real position: player?.positionSupported && Number.isFinite(player.position) ? player.position : -1
    readonly property bool live: Services.MediaPlayers.isLiveStream(player)
    readonly property bool hasTimeline: length > 0 && position >= 0 && !live
    readonly property real elapsed: timeline.scrubbing ? timeline.shownValue * length : Math.max(0, Math.min(position, length))
    // Live streams are selectable even when the automatic picker skips every source.
    readonly property bool canChoose: players.length > (player ? 1 : 0)

    signal collapseRequested()
    signal pageRequested(string requestedPage)

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: content.implicitHeight + StyleIsland.pagePaddingBottom
    width: implicitWidth
    height: implicitHeight

    Timer {
        interval: StyleIsland.positionPollInterval
        repeat: true
        running: root.active && root.playing && root.length > 0 && !root.live && !!root.player?.positionSupported
        onTriggered: root.player?.positionChanged()
    }

    Column {
        id: content

        width: parent.width

        PopoverHeader {
            width: parent.width
            title: !root.player ? "Media" : !root.playing ? "Paused" : root.live ? "Live" : "Now playing"

            RowLayout {
                spacing: StyleTokens.space12

                Widgets.CavaVisualizer {
                    barCount: StyleIsland.waveformBars
                    barWidth: StyleIsland.waveformBarWidth
                    barSpacing: StyleIsland.waveformBarSpacing
                    barHeight: StyleIsland.waveformHeight
                    enabled: root.active
                    active: root.playing
                    barColor: Colors.base0D
                    opacity: active ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: StyleTokens.motionFeedbackDuration
                            easing.type: StyleTokens.easeFade
                        }
                    }
                }

                MediaSourceLink {
                    visible: !!root.player
                    player: root.player
                    onClicked: {
                        Services.MediaPlayers.focusSource(root.player)
                        root.collapseRequested()
                    }
                }

                FilledButton {
                    visible: !root.player && !root.canChoose
                    iconSource: IconRegistry.themeIcon("audio-speakers-symbolic")
                    text: "Sound"
                    Accessible.name: "Open sound settings"
                    onClicked: root.pageRequested("sound")
                }
            }
        }

        Column {
            x: StyleIsland.pagePaddingH
            width: parent.width - x * 2
            topPadding: StyleTokens.space16
            bottomPadding: root.player ? 0 : StyleTokens.space16

            Item {
                width: parent.width
                height: StyleIsland.mediaInfoHeight

                ArtImage {
                    id: cover

                    anchors.verticalCenter: parent.verticalCenter
                    width: StyleIsland.artSize
                    height: width
                    radius: StyleIsland.artRadius
                    source: Services.MediaPlayers.artUrl(root.player)
                    isIcon: Services.MediaPlayers.isSiteIcon(root.player)

                    Rectangle {
                        anchors.fill: parent
                        radius: StyleIsland.artRadius
                        color: root.player ? StyleIsland.artScrim : Colors.base01
                        opacity: root.canChoose && (!root.player || artArea.containsMouse || artArea.activeFocus) ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: StyleTokens.motionFeedbackDuration
                                easing.type: StyleTokens.easeFade
                            }
                        }

                        ThemedIcon {
                            anchors.centerIn: parent
                            size: StyleControl.iconSizeMd
                            source: IconRegistry.themeIcon("view-list-symbolic")
                            tint: Colors.base07
                        }
                    }

                    MouseArea {
                        id: artArea

                        anchors.fill: parent
                        enabled: root.canChoose
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: enabled
                        Accessible.ignored: !enabled
                        Accessible.role: Accessible.Button
                        Accessible.name: "Choose media source"
                        Accessible.onPressAction: openSources()
                        Keys.onReturnPressed: openSources()
                        Keys.onSpacePressed: openSources()
                        onClicked: openSources()

                        function openSources() {
                            if (enabled)
                                root.pageRequested("sources")
                        }
                    }
                }

                Column {
                    anchors.left: cover.right
                    anchors.leftMargin: StyleTokens.space16
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: StyleTokens.space4

                    Text {
                        width: parent.width
                        text: {
                            if (!root.player)
                                return root.canChoose ? "Choose a source" : "Nothing playing";
                            return root.title || (root.live ? "Live stream" : "Untitled track");
                        }
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        color: Colors.base07
                        font.family: StyleTokens.fontSans
                        font.pixelSize: StyleTokens.fontSizeLg
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: {
                            if (root.player)
                                return root.artist;
                            return root.canChoose ? "Select a stream to control playback." : "Play music or a video in an app or browser to see it here.";
                        }
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: root.player ? 1 : 3
                        elide: Text.ElideRight
                        color: Colors.base05
                        font.family: StyleTokens.fontSans
                        font.pixelSize: root.player ? StylePopover.rowTitleSize : StylePopover.rowDetailSize
                    }
                }
            }

            Item {
                visible: !!root.player
                width: parent.width
                height: StyleIsland.mediaScrubberGap + timeline.height + StyleIsland.mediaTransportGap + controls.height

                Slider {
                    id: timeline

                    y: StyleIsland.mediaScrubberGap
                    width: parent.width
                    enabled: root.hasTimeline && !!root.player?.canSeek
                    opacity: enabled ? 1 : StyleTokens.opacityDisabled
                    value: root.hasTimeline ? Math.min(1, root.position / root.length) : 0
                    Accessible.name: "Playback position"
                    onMoved: fraction => {
                        if (enabled && root.player)
                            root.player.position = fraction * root.length
                    }
                }

                MediaTimeLabel {
                    anchors.left: parent.left
                    anchors.verticalCenter: controls.verticalCenter
                    seconds: root.hasTimeline ? root.elapsed : -1
                }

                HoverRow {
                    id: controls

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: timeline.bottom
                    anchors.topMargin: StyleIsland.mediaTransportGap
                    spacing: StyleIsland.transportSpacing

                    MediaTransportButton {
                        iconSource: IconRegistry.mediaIcon("skip-backward")
                        interactive: Services.MediaPlayers.canGoPrevious
                        Accessible.name: "Previous track"
                        onClicked: Services.MediaPlayers.previous(root.player)
                    }

                    MediaTransportButton {
                        iconSource: IconRegistry.mediaIcon(root.playing ? "pause" : "play")
                        iconSize: StyleIsland.transportPrimaryIconSize
                        interactive: Services.MediaPlayers.canTogglePlayback
                        Accessible.name: root.playing ? "Pause" : "Play"
                        onClicked: Services.MediaPlayers.togglePlayback(root.player)
                    }

                    MediaTransportButton {
                        iconSource: IconRegistry.mediaIcon("skip-forward")
                        interactive: Services.MediaPlayers.canGoNext
                        Accessible.name: "Next track"
                        onClicked: Services.MediaPlayers.next(root.player)
                    }
                }

                MediaTimeLabel {
                    anchors.right: parent.right
                    anchors.verticalCenter: controls.verticalCenter
                    seconds: root.hasTimeline ? Math.max(0, root.length - root.elapsed) : -1
                    remaining: true
                }
            }
        }
    }
}
