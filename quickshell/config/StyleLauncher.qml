pragma Singleton

import Quickshell

import QtQuick
import qs

Singleton {
    // A floating panel centred on the screen, like Spotlight: a search field
    // and the results, both inset like the island's fills, with corners
    // concentric with the panel.
    readonly property int width: 600
    readonly property int padding: StyleIsland.fillInset
    readonly property int surfaceRadius: StyleTokens.radiusPanel
    readonly property int rowRadius: surfaceRadius - padding
    // Where the search glyph and every result's icon start, so the field's
    // glyph stands over the column of app icons.
    // The search glyph is centred in a square as tall as the field; result
    // icons are inset so their centres share that square's centre line.
    readonly property int rowContentInset: padding + (searchHeight - iconSize) / 2
    readonly property int searchHeight: 48
    readonly property color searchFill: StyleIsland.cardFill
    readonly property int searchFontSize: StyleTokens.fontSizeLg
    readonly property int searchIconSize: 20
    readonly property int searchIconGap: StyleTokens.space12
    readonly property int resultHeight: 44
    readonly property int resultFontSize: StyleTokens.fontSizeMd
    readonly property int emptyHeight: 200
    readonly property int listMaxHeight: 352
    readonly property int iconSize: 24
    readonly property int maxResults: 100
    readonly property color text: Colors.base05
    readonly property color selection: StyleTokens.surfaceAlpha(text, 0.2)
    readonly property color placeholder: Colors.base04
}
