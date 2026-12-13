import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.config

Button {
    Layout.preferredWidth: StyleIsland.transportButtonSize
    Layout.preferredHeight: StyleIsland.transportButtonSize
    iconSize: StyleIsland.transportIconSize
    foreground: Colors.base07
    enabled: interactive
    opacity: interactive ? 1 : StyleTokens.opacityDisabled
}
