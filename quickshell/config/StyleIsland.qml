import QtQuick
import Quickshell
import Quickshell.Io
import qs
pragma Singleton

// The experimental island: one floating surface that morphs between a compact
// pill, live-activity widths, and an expanded panel. Everything here is the
// island's own vocabulary; type, spacing and radii still come from StyleTokens.
Singleton {
    id: root

    // Spacing. One value sets the air of the whole island: the page sides, the
    // gap above a page's first fill and under its last, a list's inset and a
    // grid's. It is the popovers' own `contentPaddingH`, so a bar popover and an
    // island page can never drift apart; raise that and everything here follows.
    // Anything that hugs the island's edge sits `edgeInset` in, the bar
    // popovers' own row inset. Every fill inside is concentric with the island,
    // its radius the island's less this inset: 20 - 8 = 12, Pond's row radius.
    readonly property int padding: StylePopover.contentPaddingH
    readonly property int edgeInset: StylePopover.listRowInset
    readonly property int fillRadius: expandedRadius - edgeInset
    // Anything carrying a fill (a list row, a tile, a segment track, the dock's
    // track, the launcher's field) sits on the dock's own inset, and the gap
    // between fills and above and below them is the same distance, so every
    // fill is the same distance from every edge and from its neighbour. The
    // text inside is offset to land on `padding`, under the page's titles.
    readonly property int fillInset: edgeInset
    readonly property int fillPaddingTop: edgeInset
    // The same distance again between the last content and the dock's track, on
    // every page: the track's own inset already supplies `footerInset` of it.
    readonly property int dockGap: edgeInset
    // Compact pill
    readonly property int compactHeight: 34
    // Pond's small cards are rounded rectangles, not capsules: half the panel's
    // corner. The island, its companions and the tray all take it.
    readonly property int compactRadius: StyleTokens.radiusPanel / 2
    readonly property int compactPaddingH: StyleTokens.space12
    readonly property int compactSpacing: StyleTokens.space6
    readonly property int activityArtSize: 18
    readonly property int activityArtInset: (compactHeight - activityArtSize) / 2
    readonly property int activityArtRadius: StyleTokens.thumbnailRadius(activityArtSize, compactRadius - activityArtInset)
    // The recording island floats this far off the main one's flank: close
    // enough to read as its companion, apart enough to read as a second shape.
    readonly property int companionGap: StyleTokens.space4
    // Workspace dots: quiet at rest, the current one only a little longer and
    // brighter. Each slot's hit area takes in half the gap on either side, so
    // the side padding only has to make up the rest of the clock's.
    readonly property int workspaceDotSize: 7
    readonly property int workspaceDotActiveWidth: 16
    readonly property real workspaceDotIdleOpacity: 0.5
    readonly property int workspaceDotSpacing: StyleTokens.space8
    readonly property int workspacePaddingH: compactPaddingH - workspaceDotSpacing / 2
    // Pointed at, each dot opens into its app on a chip that fills the pill
    // as concentrically as the dock's tabs fill their track.
    readonly property int workspaceChipInset: StyleTokens.space4
    readonly property int workspaceChipSize: compactHeight - workspaceChipInset * 2
    // Concentric with the capsule around it, so a chip is a capsule too, not
    // the bar's rounded square: the curves would cross at every end.
    readonly property int workspaceChipRadius: compactRadius - workspaceChipInset
    // Open, the chips nearly touch: their own padding already separates one
    // workspace's icons from the next, wider than icons within one chip.
    readonly property int workspaceChipGap: StyleTokens.space2
    readonly property int workspaceOpenPaddingH: workspaceChipInset - workspaceChipGap / 2
    readonly property int workspaceIconSize: StyleControl.iconSize
    // Snappier than the island's own resize: a hover reveal is a glance, and a
    // long ease-out tail on a small shape only reads as lag.
    readonly property int workspaceRevealDuration: 180
    readonly property int workspaceChipPadding: (workspaceChipSize - workspaceIconSize) / 2
    // Placement. Change these to move the island: `edge` is "bottom" or "top",
    // `align` is "left", "center" or "right". The surface floats off the screen
    // edge by the bar's own margin, and windows are held clear of it by a
    // spacing step beyond that.
    readonly property string edge: "bottom"
    readonly property string align: "center"
    // The workspace and recording pills: "center" hugs them to the island's
    // flanks, "spread" sends them to the screen's left and right edges, like
    // flex space-between. Spread suits a centred island; a left or right one
    // would share its edge with a pill.
    readonly property string companions: "center"
    readonly property bool companionsSpread: companions === "spread"
    readonly property bool atTop: edge === "top"
    // The one spacing around every window, shared with Hyprland through
    // hypr/spacing.lua: the island floats this far off the screen edge, and
    // Hyprland's outer gap holds windows this far from the island, so the
    // island reserves nothing beyond itself.
    property int spacingRevision: 0
    readonly property int windowSpacing: {
        const _ = spacingRevision;
        const match = spacingFile.loaded ? spacingFile.text().match(/^\s*return\s+(\d+)\s*$/m) : null;
        return match ? Number(match[1]) : StyleBar.margin;
    }
    readonly property int edgeMargin: windowSpacing
    readonly property int reservedHeight: edgeMargin + compactHeight
    // The layer window must contain the largest expanded state plus its
    // shadow; input outside the surface is masked away, so the slack is inert.
    readonly property int shadowMargin: StyleOverlay.shadowBlur + StyleOverlay.shadowOffset
    readonly property int expandedMaxHeight: 900
    // The radius follows the surface's height up to this cap, so the morph
    // from pill to panel never snaps.
    readonly property int expandedRadius: StyleTokens.radiusPanel
    // Expanded layout. The island is one width for every page, so it never
    // resizes sideways, and a page's full-width rules reach its edges.
    readonly property int pageWidth: StylePopover.panelWidth
    // Search and About want room; the footer menu keeps its own width and stays
    // centred under them.
    readonly property int wideWidth: 420
    // The footer menu: a rounded track of rounded-square tabs. The track floats off the
    // island's edge by `edgeInset` and pads its tabs by `footerTrackPadding` on
    // all four sides. Only one tab is ever lit, so the gap between tabs is never
    // seen; it is whatever makes the width divide. The tab size is
    // what the width leaves over, and the values are picked so nothing is left
    // over: 320 - 2 * 8 - 2 * 4 - 8 * 1 is nine 32px tabs exactly. Spare width
    // would go to the track's ends and make its sides wider than its top and
    // bottom.
    // Content running under the footer fades out over this stretch, measured up
    // from the island's bottom edge: it is gone by the time it reaches the track.
    // As long as the gap above the track, so a list scrolled to its end rests
    // exactly where the fade begins and its last row is whole.
    readonly property int footerFadeLength: dockGap
    readonly property int footerFadeEnd: footerHeight - footerInset
    readonly property int footerFadeStart: footerFadeEnd + footerFadeLength
    readonly property int footerTabCount: 9
    readonly property int footerInset: edgeInset
    // The gap between tabs equals the track's padding, and 7 is the value at
    // which nine even-sized tabs fill the 304px track exactly (9 × 26 + 10 × 7),
    // so no spare width piles up at the ends. Recheck it if the tab count or
    // the page width changes.
    readonly property int footerTrackPadding: 7
    readonly property int footerTabSpacing: footerTrackPadding
    // Rounded down to even, like the glyph inside it, so the glyph sits on whole
    // pixels.
    readonly property int footerTabSize: Math.floor((pageWidth - footerInset * 2 - footerTrackPadding * 2 - (footerTabCount - 1) * footerTabSpacing) / footerTabCount / 2) * 2
    readonly property int footerBadgeSize: 6
    readonly property int footerBadgeInset: StyleTokens.space4
    readonly property int footerTrackHeight: footerTabSize + footerTrackPadding * 2
    readonly property int footerHeight: footerTrackHeight + footerInset * 2
    // The air around the content of the pages built for the island. The sides
    // and top are the popovers' own inset, so the text edge is the same on every
    // page whether the island built it or reused it. Between groups the gap is
    // wider than anything inside a group, which is what reads as breathing room
    // rather than as blank space. Only pages that sit still get it: content that
    // scrolls (a reused popover's list, the launcher) runs all the way to the
    // footer.
    readonly property int pagePaddingH: padding
    // Each page owns the air above it: a header band centres its title, a page
    // without one starts its content as far from the top as from the sides.
    // The air under the last fill matches the air above the first: the
    // footer's own inset already sits between the page and its track, so the
    // page adds only what is left of `padding`.
    readonly property int pagePaddingTop: padding
    readonly property int pagePaddingBottom: dockGap - footerInset
    readonly property int footerTrackRadius: fillRadius
    readonly property int footerTabRadius: footerTrackRadius - footerTrackPadding
    // Shape motion. A shape that changes size tenfold needs longer than the
    // 100ms a popover spends scaling one percent. Opening overshoots slightly,
    // which is what reads as a spring. Nothing else does: a page that resizes
    // an open island, or the way back to the pill, takes a plain ease-out,
    // because an overshoot on a shrinking shape is a visible dip.
    readonly property int morphDuration: 400
    // About three frames at 60 Hz: long enough for both blur layers to commit.
    readonly property int blurHandoverDelay: 50
    // How far the island grows before its tint is fully the open one.
    readonly property int openTintRange: 160
    readonly property int morphEasing: Easing.OutBack
    readonly property real morphOvershoot: 0.7
    readonly property int collapseDuration: 340
    readonly property int resizeDuration: 260
    readonly property int plainEasing: StyleTokens.easeStandard
    // Content motion. Content is laid out at its final size and never reflows
    // while the shape moves; it is hidden by a veil instead (opacity, blur and a
    // slight scale), so no frame ever shows it clipped by a half-grown surface.
    readonly property int blurMax: 32
    readonly property real veilScale: 0.96
    readonly property int veilEasing: StyleTokens.easeFade
    // Opening: the compact content clears fast, the expanded content arrives
    // once the shape is already most of the way there.
    readonly property int compactOutDuration: 90
    readonly property int expandInDelay: 160
    readonly property int expandInDuration: 180
    // Closing is the same motion reversed and quicker.
    readonly property int expandOutDuration: 80
    readonly property int compactInDelay: 160
    readonly property int compactInDuration: 140
    readonly property int companionFadeDuration: 140
    readonly property int arrivalDuration: 250
    // Which of the above applies is chosen by direction. They travel together as
    // one object because the island has to pick the set *before* it flips state:
    // a Behavior that reads a binding on the very property that triggers it
    // starts before that binding has re-evaluated, and runs the previous
    // direction's timing.
    readonly property var openMotion: ({
        "shapePause": 0,
        "shapeDuration": morphDuration,
        "shapeEasing": morphEasing,
        "compactPause": 0,
        "compactDuration": compactOutDuration,
        "expandedPause": expandInDelay,
        "expandedDuration": expandInDuration
    })
    // The open morph's timing minus its overshoot, for the island's life once
    // it has finished opening.
    readonly property var restingMotion: ({
        "shapePause": 0,
        "shapeDuration": resizeDuration,
        "shapeEasing": plainEasing,
        "compactPause": 0,
        "compactDuration": compactOutDuration,
        "expandedPause": expandInDelay,
        "expandedDuration": expandInDuration
    })
    // Closing holds the shape still until the content has cleared: shrinking
    // at once carried the dock, which rides the bottom edge, up across a page
    // that was still visible.
    readonly property var closeMotion: ({
        "shapePause": expandOutDuration,
        "shapeDuration": collapseDuration,
        "shapeEasing": plainEasing,
        "compactPause": compactInDelay,
        "compactDuration": compactInDuration,
        "expandedPause": 0,
        "expandedDuration": expandOutDuration
    })
    // Locking is one short motion with no pauses: the content clears, the
    // pill closes into the padlock circle and rises, and the lock's backdrop
    // fades in, all together. Typing resizes the field on the same curve.
    readonly property int lockDuration: 240
    readonly property var lockMotion: ({
        "shapePause": 0,
        "shapeDuration": lockDuration,
        "shapeEasing": plainEasing,
        "compactPause": 0,
        "compactDuration": compactOutDuration,
        "expandedPause": 0,
        "expandedDuration": 0
    })
    // Unlocking is opening: the circle springs back into the pill and settles
    // down while the backdrop fades out, its content arriving on the way.
    readonly property var unlockMotion: ({
        "shapePause": 0,
        "shapeDuration": morphDuration,
        "shapeEasing": morphEasing,
        "compactPause": compactOutDuration,
        "compactDuration": expandInDuration,
        "expandedPause": 0,
        "expandedDuration": 0
    })
    // Locked, the circle stands this far further off its edge.
    readonly property int lockRaise: 28
    readonly property string lockGlyph: "\uf023"
    readonly property string lockGlyphFont: "JetBrainsMono Nerd Font"
    readonly property int lockGlyphSize: 14
    readonly property int lockContentFadeDuration: 120
    // The first key opens the circle straight to room for `lockInputMinDots`;
    // past that the field grows from its centre with every dot, unbounded.
    readonly property int lockDotSize: 6
    readonly property int lockDotSpacing: 5
    readonly property int lockInputMinDots: 4
    readonly property int lockInputMinWidth: compactPaddingH * 2 + lockInputMinDots * lockDotSize + (lockInputMinDots - 1) * lockDotSpacing
    function lockInputWidth(dotsWidth) {
        return Math.max(lockInputMinWidth, compactPaddingH * 2 + dotsWidth);
    }

    // For a handoff to something that screenshots or records the screen: the
    // island must already be a pill by the time that starts.
    readonly property var instantMotion: ({
        "shapePause": 0,
        "shapeDuration": 0,
        "shapeEasing": plainEasing,
        "compactPause": 0,
        "compactDuration": 0,
        "expandedPause": 0,
        "expandedDuration": 0
    })
    // A page change is one motion: the old page clears, then the new page
    // arrives while the shape resizes to it. Waiting for the resize before
    // showing it left an empty box on screen for a fifth of a second.
    readonly property int pageOutDuration: 90
    readonly property int pageInDuration: 160
    // How long a page's size must hold still before the island moves to it, and
    // the longest the island will wait for one that never does.
    readonly property int pageSizeSettle: 40
    readonly property int pageSizeLimit: 400
    // Notification: the pill opens in place into a card as wide as the toasts it
    // replaces, one body line, so the text block stands no taller than the icon
    // and a burst cannot grow the card into a panel.
    readonly property int alertWidth: StyleNotification.width
    // The panel's corner, like every floating surface. Everything inside sits
    // `alertPadding` from every edge, so the icon well and the actions are
    // concentric with it.
    readonly property int alertRadius: StyleTokens.radiusPanel
    readonly property int alertPadding: 14
    readonly property int alertIconSize: 28
    readonly property int alertIconGap: StyleTokens.space12
    readonly property int alertTitleGap: StyleTokens.space2
    readonly property int alertBodyLines: 1
    readonly property int alertActionsGap: StyleTokens.space10
    readonly property int alertActionHeight: 36
    readonly property int alertActionSpacing: StyleTokens.space8
    readonly property int alertMaxActions: 3
    // The X mirrors the icon at the other end, with a hit area larger than it
    // looks.
    readonly property int alertDismissSize: 24
    readonly property int alertDismissHitSize: 32
    readonly property int alertDismissIconSize: StyleControl.iconSize
    readonly property int alertTrailingReserve: alertPadding + alertDismissSize + StyleTokens.space8
    // A newer notification replaces the card's content in place.
    readonly property int alertSwapOut: 90
    readonly property int alertSwapIn: 200
    readonly property int alertBlurMax: 8
    // Home page: the wallpaper as a card with the time and weather printed on
    // it. The scrim darkens only its lower half, where the text sits, so the
    // picture stays the picture.
    readonly property int heroHeight: 168
    readonly property int heroRadius: fillRadius
    readonly property int heroPadding: padding
    // Decoded for the widest page that shows the wallpaper, at the 2x scale Qt
    // renders the shell at.
    readonly property int heroImageWidth: wideWidth * 2
    readonly property color heroScrim: Qt.rgba(0, 0, 0, 0.5)
    // The hero's corner chips (wallpaper action, battery): dark, since they sit
    // on the bright upper half the scrim leaves alone, and concentric with the
    // hero's corner. Inset 6 rather than 8: at 8 the concentric 6px read boxy.
    readonly property int heroActionInset: StyleTokens.space6
    // The battery chip pads its content the same on all four sides.
    readonly property int heroChipPadding: StyleTokens.space6
    readonly property int heroActionRadius: heroRadius - heroActionInset
    // The open island's cards (media, dock track): a faint lift, so they sit
    // in the glass rather than as grey slabs on it.
    readonly property color cardFill: Qt.rgba(1, 1, 1, 0.03)
    readonly property color cardHoverFill: StyleTokens.alphaLight
    readonly property color heroActionFill: heroScrim
    readonly property color heroActionHoverFill: Qt.rgba(0, 0, 0, 0.7)
    // Long enough for a wallpaper write to finish, and for a swap that never
    // lands to give the button back.
    readonly property int wallpaperSettleDelay: 300
    // A new wallpaper fades in over the old one: long enough to read as a
    // crossfade rather than a flicker.
    readonly property int wallpaperCrossfadeDuration: 400
    readonly property int wallpaperSwapTimeout: 15000
    readonly property real heroScrimStart: 0.35
    readonly property real heroDateOpacity: 0.8
    readonly property int clockLetterSpacing: -1
    readonly property int miniArtSize: 40
    readonly property int miniArtRadius: StyleTokens.thumbnailRadius(miniArtSize, fillRadius - fillInset)
    // The home card's previous, play and next: one size for all three, a step
    // above the base so the theme's light glyphs still read.
    readonly property int miniTransportIconSize: StyleControl.iconSizeMd
    readonly property int heroWeatherIconSize: StyleControl.iconSize
    // Media page
    // Laid out like the iPhone's expanded Now Playing: art and two lines of
    // text, a quiet scrubber, then bare transport glyphs where play/pause
    // stands out by size alone.
    readonly property int artSize: 56
    // As many bars as leave the title room to breathe at 320px.
    readonly property int waveformBars: 6
    readonly property int waveformBarWidth: StyleTokens.space2
    readonly property int waveformBarSpacing: StyleTokens.space2
    readonly property int waveformHeight: 12
    // The media page's art sits in the island's top-left corner.
    readonly property int artRadius: StyleTokens.thumbnailRadius(artSize, expandedRadius - pagePaddingH)
    readonly property int mediaScrubberGap: StyleTokens.space20
    readonly property int mediaTransportGap: StyleTokens.space8
    readonly property int transportHitSize: 44
    readonly property int transportIconSize: StyleControl.iconSize
    readonly property int transportPrimaryIconSize: 32
    readonly property int transportSpacing: StyleTokens.space20
    readonly property color artScrim: heroScrim
    readonly property int sourceArtSize: 32
    readonly property int sourceRowHeight: sourceArtSize + fillInset * 2
    readonly property int sourceRowSpacing: StyleTokens.space4
    // Position is published by the player only on request, so a playing track
    // is re-read on this cadence for the progress bar to move.
    readonly property int positionPollInterval: 1000
    // Tiles sit as far apart as they sit from the island's edge.
    readonly property int tileGridGap: edgeInset
    // The More page is a launcher of destinations, so its glyphs stand in
    // wells like app icons: four across fills the page in two even rows. The
    // glyph is a named exception to the 24px tile size: at 24 in a 56 well the
    // page read timid.
    readonly property int moreColumns: 4
    readonly property int moreWellSize: 56
    readonly property int moreIconSize: 28
    readonly property int moreWellRadius: StyleTokens.radiusLg
    readonly property int moreLabelGap: StyleTokens.space6
    readonly property int moreRowGap: StyleTokens.space16

    FileView {
        id: spacingFile

        path: Quickshell.env("HOME") + "/.local/share/dotfiles/defaults/hypr/spacing.lua"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onLoadedChanged: root.spacingRevision++
        onFileChanged: {
            reload();
            root.spacingRevision++;
        }
    }
}
