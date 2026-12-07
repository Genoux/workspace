import QtQuick
import Quickshell
import Qt5Compat.GraphicalEffects
import qs.config

Item {
    id: root

    property bool active: false
    property int radius: StyleTokens.radiusPanel
    property alias tint: surface.color
    property alias rimFades: surface.rimFades

    default property alias content: contentLayer.data

    signal hideFinished()

    property real revealOpacityValue: 0
    property real revealScaleValue: StyleOverlay.hiddenScale
    // The compositor's blur cannot fade: it is all there or not at all. So the
    // glass is whole for as long as the blur is on, and only the content fades
    // in; on the way out the blur goes first and the glass fades with the rest.
    // Fading glass over a blur that was already full read as a flicker.
    property bool glassShown: false

    function show() {
        hideAnimation.stop()
        glassShown = true
        showAnimation.start()
    }

    function hide() {
        showAnimation.stop()
        glassShown = false
        hideAnimation.start()
    }

    function stopHide() {
        hideAnimation.stop()
    }

    DropShadow {
        anchors.fill: surface
        source: surface
        horizontalOffset: 0
        verticalOffset: StyleOverlay.shadowOffset
        radius: StyleOverlay.shadowBlur
        samples: StyleOverlay.shadowSamples
        color: StyleOverlay.shadow
        opacity: root.revealOpacityValue
        transparentBorder: true
    }

    readonly property Region blurRegion: surface.blurRegion

    GlassSurface {
        id: surface

        anchors.fill: parent
        radius: root.radius
        blurEnabled: root.glassShown
        opacity: root.glassShown ? 1 : root.revealOpacityValue
    }

    // Only the content scales. A blur region is measured from its item's
    // geometry and not re-measured when an ancestor's scale animates, so a
    // scaled glass kept the blur of its smallest frame, short of its edges.
    Item {
        id: contentLayer

        anchors.fill: parent
        opacity: root.revealOpacityValue
        scale: root.revealScaleValue
    }

    ParallelAnimation {
        id: showAnimation

        NumberAnimation {
            target: root
            property: "revealOpacityValue"
            to: 1
            duration: StyleOverlay.showDuration
            easing.type: StyleTokens.easeFade
        }

        NumberAnimation {
            target: root
            property: "revealScaleValue"
            to: 1
            duration: StyleOverlay.showDuration
            easing.type: StyleIsland.morphEasing
            easing.overshoot: StyleIsland.morphOvershoot
        }
    }

    ParallelAnimation {
        id: hideAnimation

        NumberAnimation {
            target: root
            property: "revealOpacityValue"
            to: 0
            duration: StyleOverlay.hideDuration
            easing.type: StyleTokens.easeFade
        }

        NumberAnimation {
            target: root
            property: "revealScaleValue"
            to: StyleOverlay.hiddenScale
            duration: StyleOverlay.hideDuration
            easing.type: StyleTokens.easeStandard
        }

        onFinished: {
            if (!root.active)
                root.hideFinished()
        }
    }
}
