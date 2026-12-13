import QtQuick
import QtQuick.Controls as Controls
import qs
import qs.config

// Horizontal level control: click to set, drag to scrub, wheel to step.
//
// Button, FilledButton and PopoverAction are all discrete, so none of them owns a
// continuous value. For a volume or brightness control use LevelBar; this one
// is the thin scale, for seeking and other values read against a track.
Item {
    id: slider

    property real value: 0
    property bool wheelEnabled: true
    property bool showHandle: false
    property real step: StyleControl.sliderStep

    readonly property real shownValue: control.value
    readonly property bool scrubbing: control.pressed

    // Opts the slider out of SlidingHighlight: the scan treats anything with a
    // `hovered` property as a peer and stops descending, so declaring it false
    // here keeps the run's fill off the track when the pointer crosses it.
    readonly property bool hovered: false

    signal moved(real value)

    implicitHeight: StyleControl.sliderHitHeight
    height: implicitHeight

    // Keep the pointer in charge until release. A late server echo must
    // never move the handle out from under a drag.
    onValueChanged: if (!scrubbing) control.value = value

    Controls.Slider {
        id: control

        anchors.fill: parent
        padding: 0
        from: 0
        to: 1
        live: true
        wheelEnabled: false
        touchDragThreshold: 0
        Accessible.name: slider.Accessible.name
        Component.onCompleted: value = slider.value
        onMoved: slider.moved(value)

        background: Rectangle {
            x: control.leftPadding
            y: control.topPadding + control.availableHeight / 2 - height / 2
            width: control.availableWidth
            height: StyleControl.sliderTrackHeight
            radius: height / 2
            color: StyleTokens.alphaActive

            // Ends under the handle's centre, so the handle sits on the end of
            // the fill rather than running ahead of it.
            Rectangle {
                width: control.visualPosition * (parent.width - StyleControl.sliderHandleSize) + StyleControl.sliderHandleSize / 2
                height: parent.height
                radius: parent.radius
                color: Colors.base07
            }
        }

        handle: Rectangle {
            x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
            y: control.topPadding + control.availableHeight / 2 - height / 2
            implicitWidth: StyleControl.sliderHandleSize
            implicitHeight: implicitWidth
            radius: width / 2
            color: Colors.base07
            opacity: slider.showHandle || control.hovered || slider.scrubbing ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: StyleTokens.motionFeedbackDuration
                    easing.type: StyleTokens.easeFade
                }
            }
        }
    }

    WheelHandler {
        enabled: slider.wheelEnabled
        onWheel: event => {
            control.value += event.angleDelta.y > 0 ? slider.step : -slider.step
            slider.moved(control.value)
        }
    }
}
