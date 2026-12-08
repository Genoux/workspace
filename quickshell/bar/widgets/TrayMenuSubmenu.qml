import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// The submenu window of one row, beside the level that owns that row. A plain
// Item because Loader cannot host a bare window; `row` is set once, on load.
Item {
    id: root

    property Item row: null

    readonly property var parentLevel: row ? row.level : null
    readonly property bool ready: parentLevel !== null && submenuRows.populated

    property real windowLeft: 0
    property real windowTop: 0

    signal closeRequested()

    // Imperative, as ContextMenuPopup.resolveAnchor is: mapToItem is a method
    // call, so a declarative binding would latch a pre-layout position.
    function place() {
        const screen = parentLevel.screen;
        if (!screen)
            return;

        const submenuGap = StylePopover.contextMenuSubmenuGap;
        const gap = StylePopover.screenEdgeGap;
        // From the level, not the window: the window has shadow room round
        // its panel, which put the submenu that much below its row.
        const rowTop = row.mapToItem(parentLevel, 0, 0).y;
        const rightEdge = parentLevel.originX + parentLevel.panelWidth + submenuGap;
        const fitsRight = rightEdge + panel.width <= screen.width - gap;
        const left = fitsRight ? rightEdge : parentLevel.originX - submenuGap - panel.width;
        const top = parentLevel.originY + rowTop;

        windowLeft = Math.round(Math.max(0, left));
        windowTop = Math.round(Math.max(gap, Math.min(top, screen.height - gap - panel.height)));
    }

    onReadyChanged: {
        if (ready)
            place();
    }

    Connections {
        target: panel
        enabled: root.ready

        function onWidthChanged() {
            root.place();
        }

        function onHeightChanged() {
            root.place();
        }
    }

    PanelWindow {
        id: window

        BackgroundEffect.blurRegion: panel.blurRegion

        screen: root.parentLevel ? root.parentLevel.screen : null
        visible: root.ready
        color: StyleTokens.transparent
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: StylePopover.contextMenuNamespace

        implicitWidth: panel.width + StyleOverlay.shadowRoom * 2
        implicitHeight: panel.height + StyleOverlay.shadowRoom * 2
        mask: Region {
            item: panel
        }

        anchors {
            left: true
            top: true
        }

        margins {
            left: root.windowLeft - StyleOverlay.shadowRoom
            top: root.windowTop - StyleOverlay.shadowRoom
        }

        // The context menu's focus grab is exclusive: a window outside its list
        // gets no pointer events at all.
        onVisibleChanged: PopoverCoordinator.registerGrabPassthrough(window, visible)
        Component.onDestruction: PopoverCoordinator.registerGrabPassthrough(window, false)

        // Reaching the submenu settles a hover that was about to swap it away.
        HoverHandler {
            onHoveredChanged: {
                if (hovered && root.parentLevel)
                    root.parentLevel.cancelPending();
            }
        }

        PopoverPanel {
            id: panel

            x: StyleOverlay.shadowRoom
            y: StyleOverlay.shadowRoom
            active: true
            fitContent: true
            radius: StylePopover.contextMenuRadius

            TrayMenuRows {
                id: submenuRows

                menu: root.row ? root.row.modelData : null
                active: root.parentLevel ? root.parentLevel.active : false
                screen: root.parentLevel ? root.parentLevel.screen : null
                originX: root.windowLeft
                originY: root.windowTop
                onCloseRequested: root.closeRequested()
            }
        }
    }
}
