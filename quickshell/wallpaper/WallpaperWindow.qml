import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components

// The desktop's wallpaper, drawn by the shell. A wallpaper daemon faded on its
// own clock, so the glass that draws its own copy (WallpaperBackdrop) changed
// out of step with the desktop around it; drawn here, both share one decode
// and one fade.
PanelWindow {
    id: root

    color: "black"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Background
    // Load-bearing: matched by the no-anim-wallpaper layer rule in animations.lua.
    WlrLayershell.namespace: "quickshell-wallpaper"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Sized by the screen, not the window, so it decodes at the size
    // WallpaperBackdrop asks for before the compositor has sized the window.
    WallpaperLayers {
        width: root.screen.width
        height: root.screen.height
    }
}
