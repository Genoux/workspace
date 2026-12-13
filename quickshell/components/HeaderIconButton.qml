import QtQuick
import qs.config

Button {
    iconSize: StyleControl.iconSizeMd
    minimumWidth: StylePopover.actionHeight
    minimumHeight: StylePopover.actionHeight
    interactive: enabled
    activeFocusOnTab: enabled
    active: activeFocus
    Keys.onReturnPressed: clicked(null)
    Keys.onSpacePressed: clicked(null)
}
