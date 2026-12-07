pragma Singleton

import Quickshell

import QtQuick

Singleton {
    // The countdown uses the same restrained OSD chrome as volume, but a
    // smaller square: one changing numeral is all it needs to communicate.
    readonly property int countdownSize: 72
    // A rounded square, not a disc: macOS draws its HUD tiles at about a
    // fifth of the side, and 16 on 72 lands there.
    readonly property int countdownRadius: StyleTokens.radiusPanel

    // Preview card. A tile, not a banner: at notification width the thumbnail
    // stretched across the corner, and a capture is a picture, not text. The
    // window is right-anchored, so the card's right edge still lands on the
    // notification stack's inset — only the left edge moves in.
    readonly property int cardWidth: 180
    // 4:3, not 1:1. A square crops a 16:9 capture down to its middle third and
    // stands too tall in the corner; this keeps the tile short and still reads
    // as a picture.
    readonly property int thumbnailHeight: 135
    // The thumbnail is the whole card: no filename band, no action strip. The
    // actions live over the image and only appear on hover.
    readonly property int cardHeight: thumbnailHeight
    readonly property int previewTimeout: 8000
    // Long enough to read the check as confirmation, short enough that the card
    // is not still sitting there once you have believed it.
    readonly property int copiedHold: 700
    readonly property int posterWidth: cardWidth

    // Hover turns the thumbnail into a frosted backdrop for the actions. Keep
    // the radius below the lock screen's: this is a small preview that should
    // remain recognisable, not a privacy surface.
    readonly property real previewBlur: 0.55
    readonly property int previewBlurMax: 20

    // Icons over a photograph need the photograph dimmed to stay legible. The
    // controls themselves are ordinary FilledButtons on top of that.
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.55)
    readonly property int actionPadding: StyleTokens.space10
    // Same reason the border is stronger here: the shared hover tint is 3%
    // white, which reads against a translucent panel and disappears against a
    // photograph under a scrim. Local to this card so panel hovers stay quiet.
    readonly property color actionHover: Qt.rgba(1, 1, 1, 0.16)
    // Dismiss acts on the card, not on the capture, so it sits a size below the
    // three actions rather than competing with them.
    readonly property int dismissPadding: StyleTokens.space6

    // Both segments hold one tile row, so the band needs no slack for either.
    // Bottom padding only: the segment band above already closes on
    // segmentBandPaddingBottom, and adding air on this side of the same seam
    // would make the gap under the tabs twice the padding beside the tiles. The
    // island leaves its own page padding under the page, so it takes the tiles
    // alone.
    readonly property int bodyHeight: StylePopover.wellTileHeight
        + StylePopover.contentPaddingV
}
