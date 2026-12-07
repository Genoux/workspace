import QtQuick
import qs.config

// One dismiss for every row, card and alert.
Button {
    iconSource: IconRegistry.themeIcon("window-close-symbolic")
    iconSize: StyleControl.dismissIconSize
    paddingHorizontal: StyleControl.dismissPadding
    paddingVertical: StyleControl.dismissPadding
    interactive: true
}
