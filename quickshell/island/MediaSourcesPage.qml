pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    readonly property bool underFooter: true
    readonly property var players: Services.MediaPlayers.activePlayers

    signal pageRequested(string requestedPage)

    implicitWidth: StyleIsland.pageWidth
    implicitHeight: content.implicitHeight + StyleIsland.pagePaddingBottom
    width: implicitWidth
    height: implicitHeight

    Column {
        id: content

        width: parent.width

        PopoverHeader {
            width: parent.width
            title: "Media sources"

            FilledButton {
                id: back

                iconSource: IconRegistry.shellIcon("chevron-left")
                text: "Back"
                Accessible.role: Accessible.Button
                Accessible.name: "Back to media"
                Accessible.onPressAction: back.clicked(null)
                onClicked: root.pageRequested("media")
            }
        }

        PanelFlickable {
            id: list
            underDock: true

            width: parent.width
            height: Math.min(rows.implicitHeight, StylePopover.listMaxHeight + rows.bottomPadding)
            contentHeight: rows.implicitHeight

            Component.onCompleted: Qt.callLater(revealCurrent)

            function revealCurrent() {
                const current = sources.itemAt(root.players.indexOf(Services.MediaPlayers.player));
                if (current && current.y + current.height + rows.bottomPadding > height)
                    contentY = current.y + current.height + rows.bottomPadding - height;
            }

            SlidingHighlight {
                run: rows
            }

            Column {
                id: rows

                x: StyleIsland.fillInset
                width: list.width - x * 2
                topPadding: StyleIsland.fillPaddingTop
                bottomPadding: StyleIsland.footerFadeStart
                spacing: StyleIsland.sourceRowSpacing

                Repeater {
                    id: sources

                    model: root.players

                    Rectangle {
                        id: sourceRow

                        required property var modelData
                        readonly property bool selected: modelData === Services.MediaPlayers.player
                        readonly property bool hovered: rowArea.containsMouse
                        readonly property string trackTitle: Services.MediaPlayers.cleanField(modelData.trackTitle)
                        readonly property string appName: Services.MediaPlayers.cleanField(modelData.identity)
                        readonly property string artist: Services.MediaPlayers.cleanField(modelData.trackArtist)

                        width: rows.width
                        height: StyleIsland.sourceRowHeight
                        radius: StyleIsland.fillRadius
                        color: selected ? StyleIsland.cardFill : StyleTokens.transparent
                        Accessible.role: Accessible.ListItem
                        Accessible.name: [title.text, detail.text].filter(Boolean).join(", ")
                        Accessible.selectable: true
                        Accessible.selected: selected
                        Accessible.onPressAction: sourceRow.choose()

                        function choose() {
                            Services.MediaPlayers.selectPlayer(modelData);
                            root.pageRequested("media");
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: StylePopover.rowInset
                            anchors.rightMargin: anchors.leftMargin
                            spacing: StylePopover.rowGlyphGap

                            ArtImage {
                                Layout.preferredWidth: StyleIsland.sourceArtSize
                                Layout.preferredHeight: StyleIsland.sourceArtSize
                                radius: StylePopover.rowGlyphWellRadius
                                source: Services.MediaPlayers.artUrl(sourceRow.modelData)
                                isIcon: Services.MediaPlayers.isSiteIcon(sourceRow.modelData)
                            }

                            Column {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: StylePopover.rowLineGap

                                Text {
                                    id: title

                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: sourceRow.trackTitle || sourceRow.appName || "Untitled source"
                                    textFormat: Text.PlainText
                                    color: sourceRow.selected ? Colors.base07 : Colors.base05
                                    font.family: StyleTokens.fontSans
                                    font.pixelSize: StylePopover.rowTitleSize
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    id: detail

                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: [sourceRow.modelData.isPlaying ? "Playing" : "Paused", sourceRow.trackTitle ? sourceRow.appName : "", sourceRow.artist].filter(Boolean).join(" · ")
                                    textFormat: Text.PlainText
                                    color: Colors.base04
                                    font.family: StyleTokens.fontSans
                                    font.pixelSize: StylePopover.rowDetailSize
                                }
                            }

                            ThemedIcon {
                                visible: sourceRow.selected
                                source: IconRegistry.themeIcon("emblem-ok-symbolic")
                                tint: Colors.base07
                            }

                            ThemedIcon {
                                size: StyleControl.iconSizeMd
                                source: IconRegistry.playerIcon(sourceRow.modelData)
                                colored: true
                            }
                        }

                        MouseArea {
                            id: rowArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sourceRow.choose()
                        }
                    }
                }

                PopoverMessage {
                    visible: root.players.length === 0
                    width: parent.width
                    height: StylePopover.emptyStateHeight
                    text: "No media sources available"
                }
            }
        }
    }
}
