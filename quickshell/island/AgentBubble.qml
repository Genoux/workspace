import QtQuick
import qs.config

// A message in the agent conversation, sized by what it holds up to
// `maximumWidth`. Content sizes itself against `textReach`.
Rectangle {
    id: root

    property bool fromOwner: false
    property real maximumWidth: parent ? parent.width : 0
    readonly property real textReach: maximumWidth - StyleIsland.agentBubblePaddingH * 2
    default property alias content: holder.data

    width: holder.childrenRect.width + StyleIsland.agentBubblePaddingH * 2
    height: holder.childrenRect.height + StyleIsland.agentBubblePaddingV * 2
    radius: StyleIsland.agentBubbleRadius
    bottomRightRadius: fromOwner ? StyleIsland.agentBubbleTail : radius
    bottomLeftRadius: fromOwner ? radius : StyleIsland.agentBubbleTail
    color: fromOwner ? StyleIsland.agentPromptFill : StyleIsland.agentReplyFill

    Item {
        id: holder

        x: StyleIsland.agentBubblePaddingH
        y: StyleIsland.agentBubblePaddingV
    }
}
