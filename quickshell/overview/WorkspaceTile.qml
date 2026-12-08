import QtQuick
import qs.config
import qs.services as Services

// A workspace's background in the grid: the whole screen's wallpaper, the
// tile being the screen in miniature. Its windows are WindowSlots and its
// label and state are TileChrome, layered above.
Item {
    id: root

    required property size screenSize

    // A scissor clip, not ClippingRectangle: that renders its children
    // offscreen, one buffer per tile, and was part of the stutter.
    clip: true

    Rectangle {
        anchors.fill: parent
        color: StyleOverview.tileFill
    }

    // Decoded once at screen size and shared through the pixmap cache by
    // every tile, which shows it at a quarter of that, hence the mipmaps.
    Image {
        anchors.fill: parent
        source: Services.Wallpaper.source
        sourceSize: root.screenSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }
}
