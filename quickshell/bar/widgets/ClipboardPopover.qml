import QtQuick
import qs.components
import qs.config
import qs.services

PopoverPanel {
    id: root

    flushBottom: true
    underFooter: true

    signal dismiss()
    readonly property int limit: 15
    readonly property var recentEntries: ClipboardHistory.entries.slice(0, limit)
    readonly property int historyHeight: {
        const pitch = StylePopover.rowHeight + StylePopover.listRowSpacing
        const count = Math.min(ClipboardHistory.entries.length, limit, Math.floor(StylePopover.listMaxHeight / pitch))
        const rowsHeight = count * pitch - StylePopover.listRowSpacing
        return Math.max(StylePopover.emptyStateHeight, rowsHeight) + listStartPadding + listEndPadding
    }
    property int selectedIndex: -1

    Connections {
        target: ClipboardHistory
        function onCopied() {
            if (root.active)
                root.dismiss()
        }
    }

    onSelectedIndexChanged: {
        if (selectedIndex >= 0)
            highlight.target = entries.itemAt(selectedIndex)
    }

    onRecentEntriesChanged: {
        selectedIndex = -1
        highlight.target = null
        historyList.contentY = 0
    }

    onActiveChanged: {
        if (active) {
            selectedIndex = -1
            highlight.target = null
            historyList.contentY = 0
            ClipboardHistory.refresh()
            Qt.callLater(() => { if (root.active) root.forceActiveFocus() })
        }
    }

    function moveSelection(delta) {
        if (!recentEntries.length)
            return
        selectedIndex = Math.max(0, Math.min(recentEntries.length - 1, selectedIndex + delta))
        const row = entries.itemAt(selectedIndex)
        if (!row)
            return
        if (row.y < historyList.contentY)
            historyList.contentY = row.y
        else if (row.y + row.height > historyList.contentY + historyList.height - listEndPadding)
            historyList.contentY = row.y + row.height - historyList.height + listEndPadding
    }

    Keys.onEscapePressed: dismiss()
    Keys.onDownPressed: moveSelection(1)
    Keys.onUpPressed: moveSelection(-1)
    Keys.onReturnPressed: ClipboardHistory.copy(recentEntries[Math.max(0, selectedIndex)])
    Keys.onEnterPressed: ClipboardHistory.copy(recentEntries[Math.max(0, selectedIndex)])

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
                title: "Clipboard"
            }

            PanelFlickable {
                id: historyList
                underDock: root.embedded && root.underFooter
                width: parent.width
                height: root.historyHeight
                contentHeight: rows.implicitHeight

                SlidingHighlight {
                    id: highlight
                    radius: StylePopover.listRowRadius
                    run: rows
                }

                Column {
                    id: rows
                    width: historyList.width
                    topPadding: root.listStartPadding
                    bottomPadding: root.listEndPadding
                    spacing: StylePopover.listRowSpacing

                    Repeater {
                        id: entries
                        model: root.recentEntries

                        PopoverAction {
                            id: entryRow
                            required property var modelData
                            required property int index

                            x: root.fillInset
                            width: rows.width - x * 2
                            paddingH: StylePopover.contentPaddingH - x
                            label: modelData.filePath ? "Image" : modelData.value.replace(/\s+/g, " ").trim()
                            actionEnabled: root.active && !ClipboardHistory.busy
                            onActivated: ClipboardHistory.copy(modelData)
                            onHoveredChanged: {
                                if (hovered)
                                    root.selectedIndex = -1
                            }

                            Image {
                                anchors.right: parent.right
                                anchors.rightMargin: entryRow.paddingH
                                anchors.verticalCenter: parent.verticalCenter
                                width: StylePopover.rowHeight - StyleTokens.space8
                                height: width
                                visible: !!entryRow.modelData.filePath
                                source: visible ? "file://" + entryRow.modelData.filePath : ""
                                sourceSize.width: width * 2
                                sourceSize.height: height * 2
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                        }
                    }

                    PopoverMessage {
                        visible: root.recentEntries.length === 0
                        width: parent.width
                        height: StylePopover.emptyStateHeight
                        text: ClipboardHistory.error || "Nothing copied yet"
                    }
                }
            }

            PopoverMessage {
                visible: ClipboardHistory.error.length > 0 && root.recentEntries.length > 0
                width: parent.width
                text: ClipboardHistory.error
            }
        }
    }
}
