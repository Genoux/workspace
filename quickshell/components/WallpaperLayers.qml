import QtQuick
import qs
import qs.config
import qs.services as Services

// The current wallpaper, following every swap. A new wallpaper decodes into
// the layer behind, out of sight, then comes forward and fades in over the old
// one, so a swap never shows an empty frame or a jump.
Item {
    id: root

    // A host that outlives its own closing (a bar popover keeps its content)
    // drops the image while hidden.
    property bool shown: true
    // Both sides, so an image wider than the frame still covers it without
    // being scaled up, and in device pixels, which Qt does not apply to a
    // JPEG's sourceSize (6.12). Views of one screen keep the default, so they
    // share one decode and fade on the same frames (Services.Wallpaper).
    property size decodeSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
    // Which of the two layers is in front.
    property int front: 0
    property bool fading: false

    // A new wallpaper has been decoded and has finished fading in.
    signal refreshed()

    function showWallpaper() {
        const layer = layerRepeater.itemAt(front);
        layer.opacity = 1;
        layer.source = Services.Wallpaper.source;
    }

    // A swap that lands mid-fade hurries that fade to its end and follows it.
    // Decoded into the layer behind at once, it would hide the one still
    // fading out from under the incoming one and the screen would show
    // through; waiting out the whole fade made a quick run of swaps lag.
    function swapWallpaper() {
        if (fading) {
            layerRepeater.itemAt(front).hurry();
            return;
        }
        const incoming = layerRepeater.itemAt(1 - front);
        incoming.opacity = 0;
        incoming.source = Services.Wallpaper.source;
    }

    function release() {
        fading = false;
        for (let index = 0; index < layerRepeater.count; index++)
            layerRepeater.itemAt(index).unload();
    }

    onShownChanged: shown ? showWallpaper() : release()
    Component.onCompleted: {
        if (shown)
            showWallpaper();
    }

    Connections {
        target: Services.Wallpaper

        function onSourceChanged() {
            if (root.shown)
                root.swapWallpaper();
        }
    }

    Repeater {
        id: layerRepeater

        model: 2

        Image {
            id: layer

            required property int index
            property bool hurried: false

            // Restarted without a `from`, the fade goes on from where it is. One
            // already nearer its end than a hurried fade would take (the fade
            // is linear) is left to finish.
            function hurry() {
                if (hurried || (1 - opacity) * Colors.wallpaperFadeDuration <= Colors.wallpaperHurryDuration)
                    return;
                hurried = true;
                fadeIn.restart();
            }

            function unload() {
                fadeIn.stop();
                hurried = false;
                source = "";
            }

            anchors.fill: parent
            z: index === root.front ? 1 : 0
            sourceSize: root.decodeSize
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // While a fade runs, the layer behind still holds the outgoing image
            // (a swap waits for the fade): a Ready there is that image decoding
            // again at a new size, not a new wallpaper.
            onStatusChanged: {
                if (status !== Image.Ready || index === root.front || root.fading)
                    return;

                root.front = index;
                root.fading = true;
                hurried = false;
                fadeIn.restart();
            }

            NumberAnimation {
                id: fadeIn

                target: layer
                property: "opacity"
                to: 1
                duration: layer.hurried ? Colors.wallpaperHurryDuration : Colors.wallpaperFadeDuration
                easing.type: StyleTokens.easeFade
                onFinished: {
                    layerRepeater.itemAt(1 - layer.index).source = "";
                    root.fading = false;
                    if (layer.source.toString() === Services.Wallpaper.source.toString())
                        root.refreshed();
                    else if (root.shown)
                        root.swapWallpaper();
                }
            }
        }
    }
}
