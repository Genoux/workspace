pragma Singleton

import Quickshell

import QtQuick

// The left rail: a column of small floating cards down the screen's
// left edge, in the spirit of Pond's sidebar. Its panels are the bar's own
// popovers, opened beside it, so nothing here redraws a widget.
Singleton {
    readonly property int edgeMargin: StyleTokens.space8
    readonly property int cardWidth: 184
    readonly property int cardPadding: StyleTokens.space12
    readonly property int cardGap: StyleTokens.space8
    readonly property int cardRadius: StyleTokens.radiusPanel
    readonly property int width: cardWidth + edgeMargin * 2
    readonly property int contentWidth: cardWidth - cardPadding * 2
    // Whatever sits on a card's padding: cells, the date chip, art.
    readonly property int innerRadius: StyleTokens.innerRadius(cardRadius, cardPadding)

    // Sized together with the chip: the widest time, 12:58 PM, still leaves a
    // cardPadding gap before it, so the card keeps its padding all round.
    readonly property int clockSize: 48
    readonly property int meridiemGap: StyleTokens.space4
    readonly property int dateChipSize: 48
    readonly property int pageEndPadding: StyleTokens.space12

    readonly property int workspaceColumns: 3
    readonly property int workspaceCount: 9
    readonly property int workspaceGap: StyleTokens.space4
    readonly property int workspaceCellSize: (contentWidth - workspaceGap * (workspaceColumns - 1)) / workspaceColumns
    readonly property int workspaceIconSize: 24
    readonly property int workspaceDotSize: 4

    readonly property int artSize: 44

    // The rail's cards are tinted wallpaper, not glass, so its wells follow
    // the wallpaper: a faint grey on a dark one, a soft shade on a light one,
    // where a grey lift turns to haze.
    readonly property color wellFill: StyleTokens.toneColor(StyleTokens.alphaLight, Qt.rgba(0, 0, 0, 0.08))
    readonly property color wellActiveFill: StyleTokens.toneColor(StyleTokens.alphaActive, Qt.rgba(0, 0, 0, 0.13))
}
