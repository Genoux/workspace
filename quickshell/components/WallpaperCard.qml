import QtQuick
import Quickshell.Widgets
import qs.config

ClippingRectangle {
    id: card

    property alias shown: layers.shown
    property real scrimStart: StyleIsland.heroScrimStart
    property real scrimEnd: 1
    readonly property Item wallpaper: layers

    signal refreshed()

    radius: StyleIsland.heroRadius
    color: StyleTokens.alphaLight

    // Its own stacking context, so the layers' order never lifts an image over
    // what the host places on the card.
    WallpaperLayers {
        id: layers

        anchors.fill: parent
        onRefreshed: card.refreshed()
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: card.scrimStart; color: StyleTokens.transparent }
            GradientStop { position: card.scrimEnd; color: StyleIsland.heroScrim }
        }
    }
}
