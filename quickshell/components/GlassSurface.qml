import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import qs.config
// The glass every floating surface is drawn on: the shared translucent fill
// and Pond's card outline. The window it sits in hands `blurRegion` to
// BackgroundEffect, so the compositor blurs exactly this shape, with no
// layer rule to race the surface's first map.
Rectangle {
    id: root
    // Set on surfaces whose layer blurs with xray, seeing only the wallpaper:
    // no window can glow through them, so they take the light tint and keep
    // the wallpaper's colour. The rest need the dense panel.
    property bool overWallpaper: false
    property bool blurEnabled: true
    // A surface standing alone in the middle of the screen lets its rim fade
    // toward the bottom, lit from above, instead of framing itself.
    property bool rimFades: false
    readonly property Region blurRegion: Region {
        item: root.visible && root.blurEnabled ? blurShape : null
        radius: Math.max(0, root.radius - blurShape.anchors.margins)
    }
    color: overWallpaper ? StyleOverlay.card : StyleOverlay.surface
    border.width: rimFades ? 0 : StyleTokens.borderWidth
    border.color: StyleOverlay.edge
    antialiasing: true

    // A blur region is cut on whole pixels with no antialiasing; pulling it
    // under the outline hides its stepped corners behind the smooth stroke.
    Item {
        id: blurShape
        anchors.fill: parent
        anchors.margins: StyleTokens.borderWidth
    }

    Rectangle {
        id: fadingRim
        anchors.fill: parent
        visible: root.rimFades
        radius: root.radius
        color: StyleTokens.transparent
        border.width: StyleTokens.borderWidth
        border.color: StyleOverlay.edge
        antialiasing: true
        layer.enabled: visible
        layer.effect: OpacityMask {
            maskSource: LinearGradient {
                width: fadingRim.width
                height: fadingRim.height
                start: Qt.point(0, 0)
                end: Qt.point(0, height)
                gradient: Gradient {
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: StyleOverlay.rimFadeEnd; color: "transparent" }
                }
            }
        }
    }
}
