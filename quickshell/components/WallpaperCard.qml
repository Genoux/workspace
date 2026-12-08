import QtQuick
import Quickshell.Widgets
import qs.config

ClippingRectangle {
    id: card

    property alias shown: layers.shown

    signal refreshed()

    radius: StyleIsland.heroRadius
    color: StyleTokens.alphaLight

    // Its own stacking context, so the layers' order never lifts an image over
    // what the host places on the card.
    WallpaperLayers {
        id: layers

        anchors.fill: parent
        decodeWidth: StyleIsland.heroImageWidth
        onRefreshed: card.refreshed()
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: StyleIsland.heroScrimStart; color: StyleTokens.transparent }
            GradientStop { position: 1; color: StyleIsland.heroScrim }
        }
    }
}
