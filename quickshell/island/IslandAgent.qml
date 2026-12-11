import QtQuick
import qs
import qs.components
import qs.config

// The agent at work while no agent page is on screen: a companion beside the
// island holding the sparkle, breathing at the recording dot's pace. Clicking
// it opens the conversation.
GlassSurface {
    id: root

    signal openRequested()

    implicitWidth: StyleIsland.compactHeight
    implicitHeight: StyleIsland.compactHeight
    width: implicitWidth
    height: implicitHeight
    radius: StyleIsland.compactRadius

    ThemedIcon {
        anchors.centerIn: parent
        source: IconRegistry.themeIcon("sparkle-symbolic")
        size: StyleControl.iconSizeMd
        tint: Colors.base07

        AgentBreath on opacity {
            running: root.visible
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Open the agent"
        onClicked: root.openRequested()
    }
}
