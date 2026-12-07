import QtQuick
import qs
import qs.config

// Rounded control for a panel's primary toggle — the calendar's Today jump,
// the Bluetooth power switch. Fully round ends distinguish it from the square
// bar buttons, marking it as a control inside a surface rather than on it.
Button {
    fontSize: StyleTokens.fontSizeSm
    foreground: active ? StyleControl.chipContent : Colors.base05
    background: StyleTokens.alphaLight
    hoverBackground: StyleTokens.alphaActive
    activeBackground: StyleControl.chipFill
    paddingHorizontal: StylePopover.filledButtonPaddingH
    paddingVertical: StylePopover.filledButtonPaddingV
    radius: height / 2
    interactive: true
}
