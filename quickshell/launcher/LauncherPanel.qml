import Quickshell
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs
import qs.components
import qs.config
import qs.services as Services

Item {
    id: root

    required property var filteredEntries
    required property bool active

    implicitHeight: StyleLauncher.padding * 2 + StyleLauncher.searchHeight + listHeight

    signal launch(var entry)
    signal close

    onActiveChanged: {
        if (!active)
            results.cancelFlick()
    }

    function resetScroll() {
        results.cancelFlick()
        results.currentIndex = 0
        results.forceLayout()
        results.positionViewAtBeginning()
    }

    readonly property int listHeight: filteredEntries.length === 0
        ? StyleLauncher.emptyHeight
        : Math.min(
            filteredEntries.length * StyleLauncher.resultHeight + StyleLauncher.padding,
            StyleLauncher.listMaxHeight
        )

    // Typing breaks the declarative binding on `text`, so a reopen would keep
    // the previous query on screen while the service has already cleared it.
    function focusSearch() {
        searchInput.text = Services.Launcher.query
        searchInput.forceActiveFocus()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: StyleLauncher.searchHeight
            Layout.topMargin: StyleLauncher.padding
            Layout.leftMargin: StyleLauncher.padding
            Layout.rightMargin: StyleLauncher.padding
            radius: StyleLauncher.rowRadius
            color: StyleLauncher.searchFill

            Item {
                id: searchGlyphBox

                width: height
                height: parent.height

                ThemedIcon {
                    anchors.centerIn: parent
                    source: IconRegistry.themeIcon("system-search-symbolic")
                    size: StyleLauncher.searchIconSize
                    tint: StyleLauncher.placeholder
                }
            }

            Controls.TextField {
                id: searchInput

                anchors.fill: parent

                text: Services.Launcher.query
                placeholderText: "Search..."
                color: StyleLauncher.text
                placeholderTextColor: StyleLauncher.placeholder
                selectionColor: StyleLauncher.selection
                selectedTextColor: StyleLauncher.text
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleLauncher.searchFontSize
                verticalAlignment: TextInput.AlignVCenter
                topPadding: 0
                bottomPadding: 0
                leftPadding: StyleLauncher.rowContentInset - StyleLauncher.padding + StyleLauncher.iconSize + StyleLauncher.searchIconGap
                rightPadding: StyleLauncher.rowContentInset - StyleLauncher.padding
                enabled: root.active
                Accessible.name: placeholderText
                background: null

                onTextChanged: {
                    if (Services.Launcher.query !== text)
                        Services.Launcher.query = text
                    results.currentIndex = 0
                }

                onAccepted: root.launch(root.filteredEntries[results.currentIndex])

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        root.close()
                        event.accepted = true
                        return
                    }

                    if (event.key === Qt.Key_Down) {
                        results.currentIndex = Math.min(results.currentIndex + 1, Math.max(0, root.filteredEntries.length - 1))
                        event.accepted = true
                        return
                    }

                    if (event.key === Qt.Key_Up) {
                        results.currentIndex = Math.max(results.currentIndex - 1, 0)
                        event.accepted = true
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.topMargin: StyleLauncher.padding
            Layout.leftMargin: StyleLauncher.padding
            Layout.rightMargin: StyleLauncher.padding
            Layout.preferredHeight: root.listHeight

            ListView {
                id: results

                // Rows scroll to the panel's edge and fade there; the padding
                // is a content margin, so it shows only below the last row.
                anchors.fill: parent
                bottomMargin: StyleLauncher.padding
                layer.enabled: contentHeight > height
                layer.effect: PanelEdgeFade { view: results }
                model: ScriptModel {
                    values: root.filteredEntries
                }
                currentIndex: 0
                spacing: 0
                clip: true
                // Every delegate build resolves an icon off disk, so churning
                // them on each keystroke is the expensive part of retyping.
                reuseItems: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: root.active

                highlight: Rectangle {
                    radius: StyleLauncher.rowRadius
                    color: StyleTokens.alphaLight
                }
                // ListView paces the highlight by velocity unless duration wins.
                highlightMoveVelocity: -1
                highlightMoveDuration: StyleTokens.motionFeedbackDuration
                highlightResizeDuration: 0

                delegate: Item {
                    required property var modelData
                    required property int index

                    width: results.width
                    height: StyleLauncher.resultHeight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: StyleLauncher.rowContentInset - StyleLauncher.padding
                        anchors.rightMargin: StyleLauncher.rowContentInset - StyleLauncher.padding
                        spacing: StyleLauncher.searchIconGap

                        ThemedIcon {
                            Layout.alignment: Qt.AlignVCenter
                            source: Quickshell.iconPath(modelData.icon || "application-x-executable")
                            size: StyleLauncher.iconSize
                            colored: true
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: modelData.name
                            color: StyleLauncher.text
                            font.family: StyleTokens.fontSans
                            font.pixelSize: StyleLauncher.resultFontSize
                            font.weight: Font.Normal
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.active
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // The list scrolls under a stationary cursor during
                        // arrow-key nav; entered() would drag the selection
                        // back to whatever row slid beneath it.
                        onPositionChanged: results.currentIndex = index
                        onClicked: root.launch(modelData)
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.filteredEntries.length === 0
                text: "No Results"
                color: StyleLauncher.placeholder
                font.family: StyleTokens.fontSans
                font.pixelSize: StyleTokens.fontSizeSm
            }
        }
    }
}
