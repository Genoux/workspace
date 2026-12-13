import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.config
import qs.services as Services

PanelWindow {
    id: root

    required property var screen

    readonly property bool active: Services.ComponentGallery.visible
        && Services.ComponentGallery.screen === root.screen
    readonly property int galleryMargin: StylePopover.contentPaddingH * 2
    property bool displayed: false

    screen: root.screen
    visible: displayed
    BackgroundEffect.blurRegion: surface.blurRegion
    color: StyleTokens.transparent
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    // The general shell rule would fade the fullscreen window on top of the panel's own reveal.
    WlrLayershell.namespace: "component-gallery"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onActiveChanged: {
        if (active) {
            surface.stopHide()
            displayed = true
            surface.show()
            Qt.callLater(() => gallery.forceActiveFocus())
        } else {
            surface.hide()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Services.ComponentGallery.close()
    }

    OverlayPanel {
        id: surface

        width: Math.min(1040, Math.max(0, root.screen.width - root.galleryMargin * 2))
        height: Math.min(760, Math.max(0, root.screen.height - root.galleryMargin * 2))
        anchors.centerIn: parent
        active: root.active
        onHideFinished: root.displayed = false

        MouseArea {
            anchors.fill: parent
        }

        Loader {
            id: gallery

            anchors.fill: parent
            active: root.displayed
            source: "ComponentGallery.qml"
            Connections {
                target: gallery.item
                function onCloseRequested() {
                    Services.ComponentGallery.close()
                }
            }
        }
    }
}
