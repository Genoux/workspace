import QtQuick
import Quickshell
import qs.config

// A rail card's blur, placed by the column's position and the card's own. A
// Region given an item follows only that item's own x and y (Quickshell 0.3.2,
// core/region.cpp), and the cards keep theirs while the column slides, so a
// region by item stayed where the cards were built.
Region {
    required property Item column
    required property Item card

    x: Math.round(column.x + card.x)
    y: Math.round(column.y + card.y)
    width: card.visible ? Math.ceil(card.width) : 0
    height: card.visible ? Math.ceil(card.height) : 0
    radius: StyleRail.cardRadius + StyleTokens.borderWidth
}
