import QtQuick
import qs.config

// Stops short of the surface's sides, on the text column, as Pond's dividers
// do: a rule running edge to edge cut the glass in two.
Item {
    property int inset: StylePopover.contentPaddingH

    implicitHeight: StylePopover.separatorHeight
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: parent.inset
        anchors.rightMargin: parent.inset
        color: StyleOverlay.borderSubtle
    }
}
