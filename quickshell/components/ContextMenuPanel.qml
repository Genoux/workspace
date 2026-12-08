import QtQuick
import qs.config

// The card a context menu's rows sit on, for every level of the menu.
PopoverPanel {
    fitContent: true
    radius: StylePopover.contextMenuRadius
    startScale: StylePopover.contextMenuStartScale
    restOpacity: StyleOverlay.menuOpacity
}
