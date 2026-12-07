import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import qs.components
import qs.config
import qs.services

BarGroup {
    id: root

    required property var barWindow
    property int buttonRadius: StyleControl.buttonHeight / 2

    visible: SystemTray.items.values.length > 0

    // The indicator sits inside a wrapper sized from the row alone. BarGroup
    // sizes itself from childrenRect, so an indicator parented straight into it
    // would feed its own animated width back into the group's width, move the
    // row, and never settle — the childrenRect loop PopoverPanel warns about.
    Item {
        implicitWidth: trayRow.implicitWidth
        implicitHeight: trayRow.implicitHeight

        SlidingHighlight {
            run: trayRow
        }

        Row {
            id: trayRow

            spacing: StyleTray.rowSpacing

            Repeater {
                model: SystemTray.items

                Item {
                    id: trayDelegate

                    required property var modelData

                    readonly property bool hovered: btn.hovered
                    // Read by SlidingHighlight, so the hover fill and the open-menu
                    // fill Button paints share one shape.
                    readonly property real radius: btn.radius

                    width: btn.width
                    height: btn.height
                    implicitWidth: btn.implicitWidth
                    implicitHeight: btn.implicitHeight

                    Button {
                        id: btn

                        iconSource: trayDelegate.modelData.icon
                        radius: root.buttonRadius
                        hoverBackground: StyleTokens.transparent
                        iconSize: StyleTray.iconSize
                        // Square, so the island's tray capsule around a single
                        // icon comes out a circle rather than an upright oval.
                        minimumWidth: StyleControl.buttonWidth
                        minimumHeight: StyleControl.buttonHeight
                        interactive: true
                        active: trayPopover.open

                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                if (trayDelegate.modelData.hasMenu) {
                                    trayPopover.toggle()
                                } else {
                                    trayDelegate.modelData.secondaryActivate()
                                }
                                return
                            }
                            if (mouse.button === Qt.MiddleButton) {
                                trayDelegate.modelData.secondaryActivate()
                                return
                            }
                            // Items with no primary action of their own — only a menu —
                            // must show it here rather than fall through to activate():
                            // apps that pop their own window on Activate() have no
                            // reliable way to learn our icon's screen position, so it
                            // lands wherever they default to (often top-left of screen).
                            if (trayDelegate.modelData.onlyMenu && trayDelegate.modelData.hasMenu) {
                                trayPopover.toggle()
                                return
                            }
                            TrayFocus.activate(trayDelegate.modelData)
                        }
                    }

                    ContextMenuPopup {
                        id: trayPopover

                        // Must be qualified: an unqualified `barWindow` here resolves
                        // against the popup's own property of that name, not this
                        // widget's, and silently binds to undefined.
                        barWindow: root.barWindow
                        anchorItem: btn

                        TrayMenu {
                            active: trayPopover.open
                            trayItem: trayDelegate.modelData
                            screen: root.barWindow.screen
                            originX: trayPopover.windowLeft
                            originY: trayPopover.windowTop
                            onCloseRequested: trayPopover.open = false
                            onDismissFinished: trayPopover.finishDismissal()
                        }
                    }

                }
            }
        }
    }
}
