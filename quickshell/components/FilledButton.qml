import QtQuick
import qs
import qs.config

// A text action inside a panel — the calendar's Today jump, Clear all, Join.
// Its resting fill, not its shape, marks it as a control inside a surface; the
// corner is the shared control radius every button wears.
Button {
    fontSize: StylePopover.rowDetailSize
    minimumHeight: StylePopover.actionHeight
    minimumWidth: StylePopover.actionHeight
    iconSize: StyleControl.iconSizeMd
    iconTextSpacing: StyleTokens.space6
    foreground: active ? StyleControl.chipContent : Colors.base05
    background: StyleTokens.alphaLight
    hoverBackground: StyleTokens.alphaActive
    activeBackground: StyleControl.chipFill
    // Same height as every icon button, and icon-only the same square, so a
    // glyph and a word side by side in a header line up as one set.
    paddingHorizontal: iconOnly ? StyleControl.buttonPaddingHorizontal : StylePopover.filledButtonPaddingH
    interactive: true
}
