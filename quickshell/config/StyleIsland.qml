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
    readonly property int compactHeight: 38
    // A fill, not a capsule: the island, its companions and the tray take the
    // fill radius, so the controls 4px inside land on the control radius.
    readonly property int compactRadius: StyleTokens.radiusMd
    readonly property int compactPaddingH: StyleTokens.space16
    readonly property int compactSpacing: StyleTokens.space6
    readonly property int activityArtSize: 22
    readonly property int activityArtInset: (compactHeight - activityArtSize) / 2
    readonly property int activityArtRadius: StyleTokens.innerRadius(compactRadius, activityArtInset)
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
    readonly property int workspaceChipRadius: StyleTokens.innerRadius(compactRadius, workspaceChipInset)
    // Open, the chips nearly touch: their own padding already separates one
    // workspace's icons from the next, wider than icons within one chip.
    readonly property int workspaceChipGap: StyleTokens.space2
    readonly property int workspaceOpenPaddingH: workspaceChipInset - workspaceChipGap / 2
    readonly property int workspaceIconSize: StyleTray.iconSize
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
    // The footer menu: a rounded track of rounded-square tabs. The track floats off the
    // island's edge by `edgeInset` and pads its tabs by `footerTrackPadding` on
    // all four sides. Only one tab is ever lit, so the gap between tabs is never
    // seen; it is whatever makes the width divide. The tab size is
    // what the width leaves over, and the values are picked so nothing is left
    // over (see `footerTrackPadding`). Spare width would go to the track's ends
    // and make its sides wider than its top and bottom.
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
    // so no spare width piles up at the ends. Ten tabs only fit at 4, and the
    // dock read as cramped (tried 2026-12-11); search moved to the More page's
    // header to keep nine. Recheck it if the tab count or the page width
    // changes.
    readonly property int footerTrackPadding: 7
    readonly property int footerTabSpacing: footerTrackPadding
    // Rounded down to even, like the glyph inside it, so the glyph sits on whole
    // pixels.
    readonly property int footerTabSize: Math.floor((pageWidth - footerInset * 2 - footerTrackPadding * 2 - (footerTabCount - 1) * footerTabSpacing) / footerTabCount / 2) * 2
    readonly property int footerBadgeSize: 8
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
    readonly property int footerTabRadius: StyleTokens.innerRadius(footerTrackRadius, footerTrackPadding)
    // Shape motion. A shape that changes size tenfold needs longer than the
    // 100ms a popover spends scaling one percent. Opening overshoots slightly,
    // which is what reads as a spring. Nothing else does: a page that resizes
    // an open island, or the way back to the pill, takes a plain ease-out,
    // because an overshoot on a shrinking shape is a visible dip.
    readonly property int morphDuration: 400
    // How far the island grows before its tint is fully the open one.
    readonly property int openTintRange: 160
    // How far the island grows before its own wallpaper has fully given way to
    // the live blur: the shortest alert's growth, so no alert comes to rest
    // showing both at once.
    readonly property int backdropFadeRange: alertPadding * 2 + alertIconSize - compactHeight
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
    readonly property int alertTrailingReserve: alertPadding + StyleControl.dismissSize + StyleTokens.space8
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
    readonly property color heroScrim: Qt.rgba(0, 0, 0, 0.5)
    // The wallpaper action: dark, since it sits on the bright upper half the
    // scrim leaves alone.
    readonly property int heroActionInset: StyleTokens.space6
    readonly property int heroActionRadius: StyleTokens.innerRadius(heroRadius, heroActionInset)
    // The open island's cards (media, dock track): the resting well, the same
    // tone as a level bar's empty track beside them.
    readonly property color cardFill: StyleTokens.alphaLight
    readonly property color cardHoverFill: StyleTokens.alphaActive
    readonly property color heroActionFill: heroScrim
    readonly property color heroActionHoverFill: Qt.rgba(0, 0, 0, 0.7)
    // A swap that never lands gives the wallpaper button back after this.
    readonly property int wallpaperSwapTimeout: 15000
    readonly property real heroScrimStart: 0.35
    readonly property real heroDateOpacity: 0.8
    // The rail's clock at the rail's size, so the two read as one design.
    readonly property int heroClockSize: StyleRail.clockSize
    readonly property int clockLetterSpacing: -1
    readonly property int miniArtSize: 40
    readonly property int miniArtRadius: StyleTokens.innerRadius(fillRadius, fillInset)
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
    readonly property int artRadius: StyleTokens.innerRadius(expandedRadius, pagePaddingH)
    readonly property int mediaScrubberGap: StyleTokens.space20
    readonly property int mediaTransportGap: StyleTokens.space8
    readonly property int transportIconSize: StyleControl.iconSizeSm
    // Fluent draws on a 20px grid; scaled to 32 the pause bars' edges fell
    // between pixels and blurred. Play/pause stays at its native size.
    readonly property int transportPrimaryIconSize: StyleControl.iconSizeMd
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
    readonly property int moreColumns: 4
    readonly property int moreRows: 3
    // The agent page is one height whatever it shows, like the media page: a
    // turn streaming in scrolls the conversation instead of resizing the
    // island under the reader.
    readonly property int agentConversationHeight: 420
    // Replies are read at length, so they take the row-title size rather than
    // the 12px detail size.
    readonly property int agentReplySize: StylePopover.rowTitleSize
    readonly property int agentTurnGap: StyleTokens.space20
    readonly property int agentPartGap: StyleTokens.space8
    // The conversation reads like a messenger: the owner's messages on the
    // right in the selected chip's colours, the agent's on the left on the
    // card fill. The corner nearest the sender is tucked in, so each bubble
    // points at its side.
    readonly property int agentBubbleRadius: StyleTokens.radiusLg
    readonly property int agentBubbleTail: StyleTokens.radiusXs
    readonly property int agentBubblePaddingH: StyleTokens.space12
    readonly property int agentBubblePaddingV: StyleTokens.space8
    // The owner's bubble stops short of the far edge so the side it sits on
    // still shows when it wraps; the agent's answers take the whole column.
    readonly property real agentPromptReach: 0.82
    readonly property color agentPromptFill: StyleControl.chipFill
    readonly property color agentPromptText: StyleControl.chipContent
    readonly property color agentReplyFill: cardFill
    readonly property int agentToolHeight: StyleTokens.space16 * 2
    readonly property int agentToolRadius: StyleTokens.radiusSm
    readonly property int agentToolIconSize: StyleControl.iconSizeSm
    readonly property int agentToolGap: StyleTokens.space8
    // An opened call shows this much of what came back; the daemon already
    // cuts it to 2000 characters.
    readonly property int agentToolOutputLines: 12
    // The rule beside the thinking marks it as the agent's own notes rather
    // than its answer.
    readonly property int agentThoughtRule: StyleTokens.space2
    readonly property int agentStatusDotSize: StyleRecording.dotSize
    // Work in progress breathes at the recording dot's pace, so the shell has
    // one rhythm for "this is running".
    readonly property int agentPulseDuration: StyleRecording.pulseDuration
    readonly property real agentBreatheLow: StyleRecording.breatheLow
    readonly property int agentDotSize: StyleTokens.space6
    readonly property int agentDotGap: StyleTokens.space4
    readonly property int agentDotStagger: agentPulseDuration / 6
    // The empty page is read before the first question, so its text takes
    // the reply size and room between lines.
    readonly property int agentEmptyIconSize: 24
    // Between the ramp's steps: 14 read too small and 18 too big for a line
    // under the page header (owner, 2026-12-11).
    readonly property int agentEmptyTitleSize: 16
    readonly property real agentEmptyLineHeight: 1.3
    // Pills sized to their words: full-width rows read as a menu rather than
    // ideas to try (owner, 2026-12-11).
    readonly property int agentSuggestionHeight: StyleTokens.space16 * 2
    readonly property int agentSuggestionPaddingH: StyleTokens.space16
    readonly property int agentSuggestionGap: StyleTokens.space6
    // On the agent page the dock becomes its composer as part of the page
    // change: its tabs clear with the old page, the track grows with the shape
    // on the same curve, and the field arrives with the new page. The lit tab
    // sliding over to become the back arrow, with the track growing after it,
    // read as two motions (tried 2026-12-11).
    readonly property int dockComposerHeight: footerTrackHeight + StyleTokens.space8
    readonly property int dockComposerFooterHeight: dockComposerHeight + footerInset * 2
    // A page's blur spreads further than this row is tall, smearing its glyphs\n    // over the page above.
    readonly property int dockBlurMax: StyleTokens.space8
    // The arrow and the stop chip keep the tab's size, centred, so their
    // inset is the same on every side.
    readonly property int dockComposerInset: (dockComposerHeight - footerTabSize) / 2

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
