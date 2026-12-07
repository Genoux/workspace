import QtQuick
import qs
import qs.config

// Panel title bar: the subject on the left, one control opposite it. Children
// are placed in the trailing slot.
Item {
    id: header

    property string title: ""
    property int horizontalPadding: StylePopover.contentPaddingH
    default property alias trailing: trailingSlot.data

    implicitWidth: titleText.implicitWidth + horizontalPadding * 2 + trailingSlot.width
    implicitHeight: StylePopover.headerHeight + StylePopover.headerPaddingTop
    height: implicitHeight

    Text {
        id: titleText

        anchors.left: parent.left
        anchors.leftMargin: header.horizontalPadding
        anchors.right: trailingSlot.left
        anchors.rightMargin: StyleTokens.space8
        anchors.verticalCenter: parent.verticalCenter
        // Centres the capitals, not the line box: the box keeps descender room
        // below the letters, which left more air under a title than over it.
        anchors.verticalCenterOffset: StylePopover.headerPaddingTop / 2 + Math.round(height / 2 - (titleMetrics.ascent - titleMetrics.tightBoundingRect("H").height / 2))
        text: header.title
        color: Colors.base05
        font.family: StyleTokens.fontSans
        font.pixelSize: StyleTokens.fontSizeLg
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    FontMetrics {
        id: titleMetrics

        font: titleText.font
    }

    Item {
        id: trailingSlot

        anchors.right: parent.right
        anchors.rightMargin: header.horizontalPadding
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: StylePopover.headerPaddingTop / 2
        width: childrenRect.width
        height: childrenRect.height
    }
}
