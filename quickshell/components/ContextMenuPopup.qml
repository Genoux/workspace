import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

// Host for a system-style context menu raised from a bar item — the tray's
// right-click menu, not a bar widget panel.
//
// It deliberately does NOT reuse BarPopover. A widget panel is a piece of the
// shell's own UI: it centres on its widget and hangs off the bar.
// A context menu belongs to the application that raised it and should behave
// the way every other menu on the desktop does: pinned to the edge of the item
// that spawned it, appearing at once with no travel, and never animating into
// or out of an unrelated panel.
//
// It stays exclusive with widget panels via PopoverCoordinator, so a menu and
// the calendar are never open together.
Item {
    id: root

    required property var barWindow
    required property Item anchorItem

    property bool open: false
    property bool presented: false
    property bool exiting: false
    default property alias content: slot.data

    // Root of the panel's own content, so PopoverCoordinator can tell a click
    // inside the open panel from a click on the bar behind it.
    readonly property Item contentRoot: slot

    // Left edge of the spawning item, in screen coordinates. Resolved
    // imperatively for the same reason as BarPopover.centerX: mapToItem is a
    // method call, so as a declarative binding it would latch onto a
    // pre-layout value at construction and never update.
    property real anchorLeft: 0
    property real anchorTop: 0

    readonly property int screenWidth: (root.barWindow && root.barWindow.screen) ? root.barWindow.screen.width : 0
    // Measured from the item's top, as BarPopover does: the island's window is
    // as tall as its largest panel, so its height alone floated the menu far
    // above the icon.
    readonly property int bottomMargin: {
        const barHeight = root.barWindow ? root.barWindow.height : 0;
        return Math.round(Math.max(0, barHeight - root.anchorTop + StylePopover.barGap));
    }

    readonly property int screenHeight: (root.barWindow && root.barWindow.screen) ? root.barWindow.screen.height : 0

    // Aligned to the item's left edge rather than centred on it. Clamping to
    // the screen makes it right-align on its own near the far edge, which is
    // what a menu spawned by the last tray icon should do. screenWidth is 0
    // until the bar window resolves; clamping against it then yields a negative
    // bound and slams the menu to x=0, so the right-edge clamp waits for it.
    readonly property int windowLeft: {
        const rightLimit = root.screenWidth > 0 ? root.screenWidth - slot.width : root.anchorLeft;
        return Math.round(Math.max(0, Math.min(root.anchorLeft, rightLimit)));
    }
    // The window is bottom-anchored, so its top edge is derived. Submenus
    // position against these screen coordinates.
    readonly property int windowTop: screenHeight - bottomMargin - slot.height

    function resolveAnchor() {
        const origin = anchorItem.mapToItem(null, 0, 0);
        anchorLeft = origin.x;
        anchorTop = origin.y;
    }

    function toggle() {
        open = !open;
    }

    function finishDismissal() {
        if (!open)
            exiting = false;
    }

    onExitingChanged: {
        PopoverCoordinator.notifyExiting(root, exiting);
        if (!exiting && !open)
            presented = false;
    }

    onOpenChanged: {
        if (!open) {
            PopoverCoordinator.notifyClosed(root);
            exiting = true;
            return;
        }

        presented = true;
        exiting = false;
        resolveAnchor();
        PopoverCoordinator.requestOpen(root);
    }

    PanelWindow {
        id: overlay

        BackgroundEffect.blurRegion: slot.children[0]?.blurRegion ?? null

        screen: root.barWindow ? root.barWindow.screen : null
        visible: root.presented
        color: StyleTokens.transparent
        onClosed: root.open = false
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: StylePopover.contextMenuNamespace

        implicitWidth: slot.width + StyleOverlay.shadowRoom * 2
        implicitHeight: slot.height + StyleOverlay.shadowRoom * 2
        mask: Region {
            item: slot
        }

        anchors {
            left: true
            bottom: true
        }

        onVisibleChanged: {
            if (visible)
                root.resolveAnchor();
        }

        margins {
            left: root.windowLeft - StyleOverlay.shadowRoom
            bottom: root.bottomMargin - StyleOverlay.shadowRoom
        }

        Connections {
            target: overlay.contentItem.Window.window
            enabled: root.open && PopoverCoordinator.current === root

            function onFrameSwapped() {
                PopoverCoordinator.notifyPresented(root);
            }
        }

        HyprlandFocusGrab {
            active: root.open && PopoverCoordinator.current === root
            windows: [root.barWindow, overlay].concat(PopoverCoordinator.grabPassthroughWindows)
            onCleared: {
                if (PopoverCoordinator.current === root)
                    root.open = false;
            }
        }

        Item {
            id: slot

            x: StyleOverlay.shadowRoom
            y: StyleOverlay.shadowRoom
            width: childrenRect.width
            height: childrenRect.height
        }

    }

}
