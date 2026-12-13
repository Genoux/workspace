import QtQuick
import qs.config

Item {
    id: tabs

    property alias labels: control.labels
    property alias currentIndex: control.currentIndex
    property int inset: StylePopover.listRowInset
    signal segmentSelected(int index)

    implicitHeight: control.height + rule.height
    height: implicitHeight

    SegmentedControl {
        id: control

        x: tabs.inset
        width: parent.width - 2 * x
        height: StyleControl.panelTabHeight
        onSegmentSelected: index => tabs.segmentSelected(index)
    }

    PopoverSeparator {
        id: rule
        width: parent.width
        anchors.bottom: parent.bottom
    }
}
