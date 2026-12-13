pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs
import qs.bar.widgets as Widgets
import qs.components
import qs.config

FocusScope {
    id: root

    signal closeRequested()

    property int galleryPage: 1
    readonly property int inset: StylePopover.contentPaddingH + StyleTokens.space8
    readonly property int gutter: StylePopover.contentPaddingH * 2

    readonly property int columns: pageLoader.width >= (StylePopover.panelWidth + StylePopover.padding * 2) * 2 + gutter ? 2 : 1
    readonly property int sectionWidth: Math.floor((pageLoader.width - gutter * (columns - 1)) / columns)

    focus: true
    Keys.onEscapePressed: closeRequested()

    PopoverHeader {
        id: header
        width: parent.width
        horizontalPadding: root.inset
        title: "Design system"

        DismissButton {
            onClicked: root.closeRequested()
        }
    }

    PanelTabs {
        id: navigation
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        inset: root.inset
        labels: ["Theme", "Components", "Widgets", "Icons"]
        currentIndex: root.galleryPage
        onSegmentSelected: index => root.galleryPage = index
    }

    Loader {
        id: pageLoader
        anchors.top: navigation.bottom
        anchors.bottom: parent.bottom
        anchors.left: navigation.left
        anchors.right: navigation.right
        anchors.leftMargin: root.inset
        anchors.rightMargin: root.inset
        focus: true
        sourceComponent: [themePage, controlPage, widgetPage, iconPage][root.galleryPage]
    }

    component Page: PanelFlickable {
        default property alias sections: grid.data
        contentHeight: grid.implicitHeight + root.inset * 2

        Grid {
            id: grid
            width: parent.width
            y: root.inset
            columns: root.columns
            rowSpacing: root.inset
            columnSpacing: root.gutter
        }
    }

    component Note: Text {
        color: Colors.base04
        font.family: StyleTokens.fontSans
        font.pixelSize: StylePopover.rowDetailSize
        elide: Text.ElideRight
    }

    component Section: Column {
        id: section

        required property string title
        property string detail: ""
        default property alias samples: examples.data

        width: root.sectionWidth
        spacing: StyleTokens.space12

        RowLayout {
            width: parent.width
            spacing: StyleTokens.space8

            Note {
                Layout.fillWidth: true
                text: section.title
                font.pixelSize: StyleTokens.fontSizeLg
                font.weight: Font.DemiBold
                color: Colors.base06
            }

            Note {
                text: section.detail
            }
        }

        Column {
            id: examples
            width: parent.width
            spacing: StyleTokens.space8
        }
    }

    component Sample: Column {
        id: specimen
        required property string caption
        default property alias preview: slot.data
        spacing: StyleTokens.space8

        RowLayout {
            id: slot
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.max(StylePopover.actionHeight, implicitHeight)
        }

        Note {
            anchors.horizontalCenter: parent.horizontalCenter
            text: specimen.caption
        }
    }

    component Samples: Flow {
        width: parent.width
        spacing: StylePopover.contentPaddingH
    }

    Component {
        id: controlPage

        Page {
            Section {
                title: "Buttons"
                detail: StylePopover.actionHeight + " px"

                Samples {
                    Sample {
                        caption: "Icon"
                        FilledButton { iconName: "system-search-symbolic" }
                    }
                    Sample {
                        caption: "Default"
                        FilledButton { text: "Cancel" }
                    }
                    Sample {
                        caption: "Selected"
                        FilledButton { text: "Connect"; active: true }
                    }
                    Sample {
                        caption: "Disabled"
                        FilledButton {
                            text: "Join"
                            interactive: false
                            opacity: StyleTokens.opacityDisabled
                        }
                    }
                }
            }

            Section {
                title: "Toggles"
                detail: StyleControl.toggleWidth + " × " + StyleControl.toggleHeight + " px"

                Samples {
                    Sample {
                        caption: firstToggle.checked ? "On" : "Off"
                        Toggle {
                            id: firstToggle
                            checked: true
                            onToggled: checked = !checked
                        }
                    }
                    Sample {
                        caption: secondToggle.checked ? "On" : "Off"
                        Toggle {
                            id: secondToggle
                            onToggled: checked = !checked
                        }
                    }
                    Sample {
                        caption: "Disabled"
                        Toggle { checked: true; interactive: false }
                    }
                }
            }

            Section {
                title: "Segmented control"
                detail: StyleControl.segmentHeight + " px"

                SegmentedControl {
                    width: parent.width
                    labels: ["Output", "Input", "Apps"]
                    currentIndex: 1
                    onSegmentSelected: index => currentIndex = index
                }
            }

            Section {
                title: "Slider"
                detail: Math.round(seek.shownValue * 100) + "%"

                Item {
                    width: parent.width
                    height: StyleControl.segmentHeight

                    Slider {
                        id: seek
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        value: 0.42
                        onMoved: next => value = next
                    }
                }
            }

            Section {
                title: "Action tiles"
                detail: "Capture"

                Row {
                    id: modes
                    property int selected: 1
                    width: parent.width
                    spacing: StyleTokens.space8

                    Repeater {
                        model: ["Region", "Window", "Screen"]

                        PopoverTile {
                            required property int index
                            required property string modelData
                            width: (modes.width - modes.spacing * 2) / 3
                            iconSource: IconRegistry.captureIcon("shot-" + modelData.toLowerCase())
                            label: modelData
                            active: modes.selected === index
                            onActivated: modes.selected = index
                        }
                    }
                }
            }

            Section {
                title: "Level bars"
                detail: StyleControl.levelBarHeight + " px"

                LevelBar {
                    width: parent.width
                    label: "Volume"
                    value: 0.62
                    onMoved: next => value = next
                    onMuteRequested: muted = !muted
                }

                LevelBar {
                    width: parent.width
                    label: "Microphone"
                    value: 0.34
                    muted: true
                    onMoved: next => value = next
                    onMuteRequested: muted = !muted
                }
            }

            Section {
                title: "Bar controls"
                detail: StyleControl.buttonHeight + " px"

                Samples {
                    Sample {
                        caption: "Icon"
                        Button { iconName: "system-search-symbolic"; interactive: true }
                    }
                    Sample {
                        caption: "Label"
                        Button { iconName: "utilities-terminal-symbolic"; text: "Terminal"; interactive: true }
                    }
                    Sample {
                        caption: "Group"
                        BarGroup {
                            Row {
                                id: workspaces
                                property int selected: 2

                                Repeater {
                                    model: [1, 2, 3]
                                    Button {
                                        required property int modelData
                                        text: modelData
                                        interactive: true
                                        active: workspaces.selected === modelData
                                        onClicked: workspaces.selected = modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Section {
                title: "Row actions"
                detail: "Click to confirm"

                Samples {
                    Sample {
                        caption: disconnect.confirming ? "Confirm" : "At rest"
                        RowActions {
                            id: disconnect
                            hovered: true
                            showDisconnect: true
                            onDisconnectRequested: confirming = false
                        }
                    }
                    Sample {
                        caption: forget.confirming ? "Confirm" : "At rest"
                        RowActions {
                            id: forget
                            confirming: true
                            hovered: true
                            showRemove: true
                            onRemoveRequested: confirming = false
                        }
                    }
                }
            }
        }
    }

    Component {
        id: themePage

        Page {
            Section {
                title: "Palette"
                detail: "Matugen"

                Repeater {
                    model: [
                        { label: "Surfaces", start: 0, count: 4 },
                        { label: "Content", start: 4, count: 4 },
                        { label: "Accents", start: 8, count: 8 }
                    ]

                    Column {
                        id: group
                        required property var modelData
                        width: parent.width
                        spacing: StyleTokens.space8

                        Note { text: group.modelData.label }

                        Grid {
                            id: swatches
                            width: parent.width
                            columns: 4
                            spacing: StyleTokens.space8

                            Repeater {
                                model: group.modelData.count

                                Column {
                                    id: swatch
                                    required property int index
                                    readonly property string role: "base0" + "0123456789ABCDEF"[group.modelData.start + index]
                                    width: Math.floor((swatches.width - swatches.spacing * 3) / 4)
                                    spacing: StyleTokens.space4

                                    Rectangle {
                                        id: sample
                                        width: parent.width
                                        height: StylePopover.actionHeight
                                        radius: StyleTokens.radiusXs
                                        color: Colors[swatch.role]
                                        border.color: StyleOverlay.borderSubtle
                                        border.width: StyleTokens.borderWidth
                                    }

                                    Note {
                                        text: swatchHover.hovered ? sample.color.toString() : swatch.role
                                        font.family: StyleTokens.fontMono
                                        font.pixelSize: StylePopover.captionSize
                                    }

                                    HoverHandler { id: swatchHover }
                                }
                            }
                        }
                    }
                }
            }

            Section {
                title: "Typography"
                detail: StyleTokens.fontDisplay + " / " + StyleTokens.fontSans

                Repeater {
                    model: [
                        { role: "Display", size: StyleTokens.fontSizeDisplay, weight: Font.Light },
                        { role: "Headline", size: StyleTokens.fontSizeXl, weight: Font.Light },
                        { role: "Panel title", size: StylePopover.headingSize, family: StyleTokens.fontDisplay, weight: Font.Normal },
                        { role: "Row title", size: StylePopover.rowTitleSize, weight: Font.Medium },
                        { role: "Detail", size: StylePopover.rowDetailSize, weight: Font.Normal },
                        { role: "Caption", size: StylePopover.captionSize, weight: Font.Normal },
                        { role: "Bar label", size: StyleTokens.fontSizeSm, weight: Font.Normal },
                        { role: "Metadata", size: StyleTokens.fontSizeXs, weight: Font.Normal }
                    ]

                    RowLayout {
                        id: typeSample
                        required property var modelData
                        width: parent.width
                        height: Math.max(StyleControl.buttonHeight, implicitHeight)

                        Note {
                            Layout.fillWidth: true
                            text: typeSample.modelData.role
                            color: Colors.base05
                            font.family: typeSample.modelData.family ?? StyleTokens.fontSans
                            font.pixelSize: typeSample.modelData.size
                            font.weight: typeSample.modelData.weight
                        }

                        Note { text: typeSample.modelData.size + " px" }
                    }
                }
            }

            Section {
                title: "Panel dimensions"
                detail: StylePopover.panelWidth + " px wide"

                Samples {
                    Repeater {
                        model: [
                            { label: "Fill inset", size: StylePopover.listRowInset },
                            { label: "Text inset", size: StylePopover.contentPaddingH },
                            { label: "Control", size: StylePopover.actionHeight },
                            { label: "Header", size: StylePopover.headerHeight },
                            { label: "List row", size: StylePopover.listRowHeight }
                        ]

                        Sample {
                            id: dimension
                            required property var modelData
                            caption: modelData.label
                            Note {
                                text: dimension.modelData.size + " px"
                                color: Colors.base05
                                font.pixelSize: StylePopover.rowTitleSize
                                font.weight: Font.Medium
                            }
                        }
                    }
                }
            }

            Section {
                title: "Corner radii"
                detail: StyleTokens.borderWidth + " px border"

                Samples {
                    Repeater {
                        model: [StyleTokens.radiusXs, StyleTokens.radiusSm, StyleTokens.radiusMd, StyleTokens.radiusLg, StyleTokens.radiusPanel]

                        Sample {
                            id: cornerSample
                            required property int modelData
                            caption: modelData + " px"
                            Rectangle {
                                implicitWidth: StyleTokens.radiusPanel * 2
                                implicitHeight: implicitWidth
                                color: StyleTokens.alphaActive
                                radius: cornerSample.modelData
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: widgetPage

        Page {
            Column {
                width: root.sectionWidth
                spacing: root.inset

                Note { text: "Live widgets control your desktop." }

                Widgets.CapturePopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                }
                Widgets.VolumePopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                }
                Widgets.NetworkPopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                    Component.onDestruction: active = false
                }
            }

            Column {
                width: root.sectionWidth
                spacing: root.inset

                Widgets.ClockPopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                }
                Widgets.WeatherPopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                }
                Widgets.BluetoothPopover {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: true
                    Component.onDestruction: active = false
                }
            }
        }
    }

    Component {
        id: iconPage

        Item {
            id: catalog
            property var installed: ({})
            readonly property var icons: [...new Set([...Object.keys(IconRegistry.ownIcons), ...Object.keys(installed)])].sort()
            readonly property string query: filter.text.trim().toLowerCase()
            readonly property var matches: query ? icons.filter(name => name.includes(query)) : icons

            RowLayout {
                id: toolbar
                width: parent.width
                y: StyleTokens.space12
                spacing: StyleTokens.space16

                Note {
                    Layout.fillWidth: true
                    text: catalog.matches.length + " symbolic icons"
                    font.pixelSize: StylePopover.rowTitleSize
                    font.weight: Font.Medium
                    color: Colors.base05
                }

                PanelSearchField {
                    id: filter
                    Layout.preferredWidth: Math.min(StylePopover.panelWidth, catalog.width / 2)
                    placeholder: "Filter icons"
                    onTextChanged: iconsView.positionViewAtBeginning()
                }
            }

            GridView {
                id: iconsView
                anchors.top: toolbar.bottom
                anchors.topMargin: StyleTokens.space16
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                cellWidth: Math.floor(width / Math.max(1, Math.floor(width / StylePopover.minWidth)))
                cellHeight: StylePopover.listRowHeight + StylePopover.actionHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: catalog.matches

                delegate: Column {
                    id: iconCell
                    required property string modelData
                    width: iconsView.cellWidth
                    spacing: StyleTokens.space8

                    ThemedIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: IconRegistry.ownIcons[iconCell.modelData] ?? catalog.installed[iconCell.modelData]
                        size: StylePopover.tileIconSize
                    }

                    Note {
                        width: parent.width - StyleTokens.space8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: iconCell.modelData
                        font.family: StyleTokens.fontMono
                        font.pixelSize: StylePopover.captionSize
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                }
            }

            Process {
                command: ["find", "/usr/share/icons/MacTahoe", "-path", "*/symbolic/*.svg"]
                running: true

                stdout: StdioCollector {
                    onStreamFinished: {
                        const paths = {}
                        for (const path of text.split("\n").filter(Boolean)) {
                            const name = path.slice(path.lastIndexOf("/") + 1, -4)
                            paths[name] = "file://" + path
                        }
                        catalog.installed = paths
                    }
                }
            }
        }
    }
}
