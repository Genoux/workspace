import QtQuick
import qs
import qs.config

Item {
    id: control

    property var labels: []
    property color textColor: Colors.base04
    // Controlled, not self-managing: the owner holds the current index and this
    // only asks for a new one. Assigning currentIndex from inside would overwrite
    // the owner's binding on first click, and every later programmatic change —
    // resetting the tab when the panel closes, say — would move the content while
    // leaving the segments showing the stale one.
    property int currentIndex: 0
    readonly property int segmentGap: StyleControl.segmentInset
    signal segmentSelected(int index)

    implicitHeight: StyleControl.segmentHeight
    height: implicitHeight

    Rectangle {
        readonly property Item current: segments.count > 0 ? segments.itemAt(control.currentIndex) : null
        visible: !!current
        width: current ? current.labelWidth + StyleTokens.space16 : 0
        height: StyleControl.segmentMarkerHeight
        anchors.bottom: parent.bottom
        x: current ? Math.round(segmentRow.x + current.x + (current.width - width) / 2) : 0
        color: Colors.base0D
        radius: height / 2

        Behavior on x {
            NumberAnimation {
                duration: StyleTokens.motionFeedbackDuration
                easing.type: StyleTokens.easeStandard
            }
        }
    }

    Row {
        id: segmentRow

        anchors.fill: parent
        anchors.margins: control.segmentGap
        spacing: control.segmentGap

        Repeater {
            id: segments

            model: control.labels

            Rectangle {
                id: segment

                required property int index
                required property var modelData

                readonly property bool selected: segment.index === control.currentIndex

                width: (segmentRow.width - segmentRow.spacing * Math.max(0, control.labels.length - 1))
                    / Math.max(1, control.labels.length)
                height: segmentRow.height
                readonly property int labelWidth: label.paintedWidth
                radius: StyleTokens.radiusSm
                color: area.containsMouse && !segment.selected
                    ? StyleTokens.alphaLight
                    : StyleTokens.transparent

                Behavior on color {
                    ColorAnimation {
                        duration: StyleTokens.motionFeedbackDuration
                        easing.type: StyleTokens.easeFade
                    }
                }

                Text {
                    id: label
                    anchors.centerIn: parent
                    text: segment.modelData
                    width: parent.width - StyleTokens.space8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    color: segment.selected ? StyleControl.selectionContent : (area.containsMouse ? Colors.base05 : control.textColor)
                    font.family: StyleTokens.fontSans
                    font.pixelSize: StylePopover.rowTitleSize
                    font.weight: segment.selected ? Font.Medium : Font.Normal

                    Behavior on color {
                        ColorAnimation {
                            duration: StyleTokens.motionFeedbackDuration
                            easing.type: StyleTokens.easeFade
                        }
                    }
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.PageTab
                    Accessible.name: segment.modelData
                    Accessible.selected: segment.selected
                    Accessible.onPressAction: control.segmentSelected(segment.index)
                    onClicked: control.segmentSelected(segment.index)
                }
            }
        }
    }
}
