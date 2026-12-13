import QtQuick
import Qt5Compat.GraphicalEffects
import qs.config

// Keep the first and last rows fully opaque when they reach their stops.
OpacityMask {
    id: fade

    required property Flickable view
    property bool fadeTop: false
    readonly property real ramp: Math.min(0.5, StyleIsland.footerFadeLength / Math.max(1, view.height))

    maskSource: Rectangle {
        width: fade.view.width
        height: fade.view.height
        gradient: Gradient {
            GradientStop {
                position: 0
                color: fade.fadeTop && !fade.view.atYBeginning ? StyleTokens.transparent : "black"
            }
            GradientStop { position: fade.ramp; color: "black" }
            GradientStop { position: 1 - fade.ramp; color: "black" }
            GradientStop {
                position: 1
                color: fade.view.atYEnd ? "black" : StyleTokens.transparent
            }
        }
    }
}
