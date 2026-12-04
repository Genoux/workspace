import QtQuick
import qs.config

// What the grid draws over a tile's windows: its state backdrop and its number.
Item {
    id: root

    // The workspace number.
    required property string label
    // The workspace's own name, or empty when it only has its id.
    required property string name
    // 0 with this tile filling the screen, 1 in the grid. Everything here
    // scales by it, so the first and last frames of the zoom are the screen.
    required property real zoomProgress
    // False from the moment a choice is made: gone for the zoom into it.
    required property bool interactive
    required property bool current
    required property bool selected

    readonly property real chrome: root.interactive ? root.zoomProgress : 0
    // Eased toward 1 on the hovered tile.
    property real highlight: root.selected && root.interactive ? 1 : 0

    Behavior on highlight {
        NumberAnimation {
            duration: StyleOverview.hoverDuration
            easing.type: StyleTokens.easeStandard
        }
    }

    // State is a white backdrop, no rings: faint on the current workspace,
    // stronger under the pointer.
    Rectangle {
        anchors.fill: parent
        opacity: root.chrome * Math.max(root.highlight, root.current ? StyleOverview.currentTintLevel : 0)
        color: StyleOverview.stateTint
    }

    Rectangle {
        id: numberLabel

        anchors.centerIn: parent
        opacity: root.chrome
        width: StyleOverview.labelSize
        height: StyleOverview.labelSize
        radius: width / 2
        color: StyleOverview.labelFill

        Text {
            anchors.centerIn: parent
            text: root.label
            color: StyleOverview.labelText
            font.family: StyleTokens.fontSans
            font.pixelSize: StyleOverview.labelFontSize
        }
    }

    // Only a name the user gave: Hyprland names every workspace by its id
    // until renamed, and the number already stands for the tile.
    Rectangle {
        anchors.top: numberLabel.bottom
        anchors.topMargin: StyleOverview.nameGap
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.name !== ""
        opacity: root.chrome
        width: Math.min(nameText.implicitWidth + StyleOverview.namePaddingH * 2, root.width - StyleOverview.namePaddingH * 2)
        height: StyleOverview.nameHeight
        radius: height / 2
        color: StyleOverview.labelFill

        Text {
            id: nameText

            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - StyleOverview.namePaddingH * 2)
            text: root.name
            elide: Text.ElideRight
            color: StyleOverview.labelText
            font.family: StyleTokens.fontSans
            font.pixelSize: StyleOverview.nameFontSize
        }
    }
}
