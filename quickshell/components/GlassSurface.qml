import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import qs.config
// The glass every floating surface is drawn on: the shared translucent fill
// and Pond's card outline. Without a `backdrop`, the window it sits in hands
// `blurRegion` to BackgroundEffect, so the compositor blurs exactly this
// shape, with no layer rule to race the surface's first map.
Rectangle {
    id: root
    property bool blurEnabled: true
    // A surface standing alone in the middle of the screen lets its rim fade
    // toward the bottom, lit from above, instead of framing itself.
    property bool rimFades: false
    // A WallpaperBackdrop shown through the glass in place of the compositor's
    // blur, cut to this shape with antialiased corners. No window can glow
    // through it, so the glass takes the light tint and keeps the wallpaper's
    // colour; the rest need the dense panel. The surface sits at
    // backdropFrame's origin, read in the backdrop's coordinates: the frame is
    // the window-level item this surface fills, since a nested item's own x
    // and y say nothing about where it is in the window.
    property Item backdrop: null
    property Item backdropFrame: root
    // 0 is the glass at rest, at restOpacity: light on its own wallpaper,
    // dense over the compositor's live blur unless told otherwise. 1 is the
    // dense glass that floats over windows.
    property real depth: 0
    property real restOpacity: backdrop ? StyleOverlay.islandOpacity : StyleOverlay.floatingOpacity
    // A floating window behind the glass, which its own wallpaper would paint
    // over: it crosses to the live blur, and the window it sits in must ask
    // for that blur while windowCover is above 0.
    property bool overWindow: false
    property real windowCover: overWindow ? 1 : 0
    readonly property real shownDepth: Math.max(depth, windowCover)
    property real backdropOpacity: 1 - shownDepth
    // The whole shape, out to the rim. Inset under the outline, the stepped
    // corners of the region hid behind the stroke, but the light tint let the
    // unblurred ring between them read as a sharp border all the way round.
    // A region is cut on whole pixels; at the card's own radius its corner
    // steps stood outside the smooth arc as a jagged blurred fringe. Rounder
    // by a pixel, they fall inside it, under the tint.
    readonly property Region blurRegion: Region {
        item: root.visible && root.blurEnabled ? root : null
        radius: root.radius + StyleTokens.borderWidth
    }
    color: Qt.alpha(StyleOverlay.glassTint, restOpacity + (StyleOverlay.floatingOpacity - restOpacity) * shownDepth)
    border.width: rimFades ? 0 : StyleTokens.borderWidth
    border.color: StyleOverlay.edge
    antialiasing: true

    Behavior on windowCover {
        NumberAnimation {
            duration: StyleOverlay.windowCoverDuration
            easing.type: StyleTokens.easeFade
        }
    }

    Loader {
        z: -1
        anchors.fill: parent
        active: root.backdrop !== null
        sourceComponent: Item {
            opacity: root.backdropOpacity

            ShaderEffectSource {
                id: backdropSlice

                anchors.fill: parent
                visible: false
                sourceItem: root.backdrop
                sourceRect: Qt.rect(root.backdropFrame.x, root.backdropFrame.y, width, height)
            }

            Rectangle {
                id: backdropShape

                anchors.fill: parent
                visible: false
                radius: root.radius
                antialiasing: true
                layer.enabled: true
            }

            OpacityMask {
                anchors.fill: parent
                source: backdropSlice
                maskSource: backdropShape
            }
        }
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
