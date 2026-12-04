import QtQuick
import qs
import qs.components
import qs.config
import qs.services as Services

Button {
    id: root

    required property var barWindow

    interactive: true
    iconSource: IconRegistry.barControlIcon("dotfiles")
    active: popover.open
    onClicked: popover.toggle()
    Accessible.name: "Updates"

    Connections {
        target: Services.Updates
        function onToggleRequested(screen) {
            if (screen === root.barWindow.screen)
                popover.toggle()
        }
    }

    Rectangle {
        visible: Services.Updates.updateAvailable
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: StyleTokens.space4
        anchors.topMargin: StyleTokens.space4
        width: 5
        height: 5
        radius: width / 2
        color: Colors.base0D
    }

    BarPopover {
        id: popover

        barWindow: root.barWindow
        anchorItem: root

        UpdatesPopover {
            active: popover.open
            onCollapseRequested: popover.open = false
        }
    }
}
