import QtQuick
import qs.config

// One dismiss for every row: a bare glyph whose square only fills under the
// pointer, as quiet as the row hover it appears on.
Button {
    iconSource: IconRegistry.themeIcon("window-close-symbolic")
    iconSize: StylePopover.dismissIconSize
    paddingHorizontal: (StylePopover.dismissSize - StylePopover.dismissIconSize) / 2
    paddingVertical: paddingHorizontal
    minimumWidth: StylePopover.dismissSize
    minimumHeight: StylePopover.dismissSize
    radius: StylePopover.dismissRadius
    hoverBackground: StyleTokens.alphaActive
    interactive: true
}
