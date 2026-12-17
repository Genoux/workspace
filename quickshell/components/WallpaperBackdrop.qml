import QtQuick
import QtQuick.Effects
import qs.config
import qs.services as Services

// The wallpaper blurred, for glass that blurs it itself instead of asking the
// compositor. A compositor blur region is cut on whole pixels, so its rounded
// corners are staircases, and a live one takes in the windows near it. Glass
// that only ever stands over the wallpaper draws this behind it instead and
// cuts it with antialiased corners.
Item {
    id: root

    required property var screen
    // Where this item's origin lies on the screen; a layer surface is not told
    // its own position, so its host works it out from its anchors.
    property real screenX: 0
    property real screenY: 0

    // Cropped to the screen exactly as WallpaperWindow crops it, so it shares
    // that decode and fade. Padded for the blur's reach instead, the crop
    // scaled up with the padding and every slice sat off the wallpaper beside
    // it; at the screen's edge the blur repeats the edge pixels (the layer
    // clamps), so it does not fade there either.
    WallpaperLayers {
        id: wallpaper

        x: -root.screenX
        y: -root.screenY
        width: root.screen?.width ?? 0
        height: root.screen?.height ?? 0
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: wallpaper
        source: wallpaper
        blurEnabled: true
        blur: 1
        blurMax: StyleOverlay.wallpaperBlurMax
        autoPaddingEnabled: false
    }

    // Hyprland 0.57.2 draws dim_special beneath the shell's layers, and this
    // wallpaper is drawn over it, so it dims itself to match.
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Services.SpecialWorkspace.isShownOn(root.screen) ? Services.SpecialWorkspace.dim : 0

        Behavior on opacity {
            NumberAnimation {
                duration: StyleOverlay.specialDimDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: StyleOverlay.specialDimCurve
            }
        }
    }
}
