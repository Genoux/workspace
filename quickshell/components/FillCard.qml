import QtQuick
import QtQuick.Layouts
import qs.config

// A card of content standing on a panel's glass: the island's fill, its fill
// corner, and the same padding on every side. Children stack in a column.
Rectangle {
    id: card

    default property alias content: stack.data
    property int padding: StyleIsland.heroPadding

    implicitHeight: stack.implicitHeight + padding * 2
    radius: StyleIsland.fillRadius
    color: StyleIsland.cardFill

    ColumnLayout {
        id: stack

        x: card.padding
        y: card.padding
        width: card.width - card.padding * 2
        spacing: 0
    }
}
