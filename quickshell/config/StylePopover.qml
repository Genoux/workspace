import QtQuick
import Quickshell
pragma Singleton

Singleton {
    readonly property int padding: StyleTokens.space4
    // EXPERIMENTAL — was space4, then space2. One pixel: enough that the panel's
    // own hairline border still reads as its edge rather than merging into the
    // bar, and nothing more.
    readonly property int barGap: StyleTokens.space4
    // A panel pushed against a screen edge reads as clipped rather than placed.
    // Hold it off by the same inset the bar keeps from that edge.
    readonly property int screenEdgeGap: StyleBar.margin
    readonly property int panelWidth: 320
    readonly property int minWidth: 184
    // Content like the tray menu populates asynchronously (QsMenuOpener is a
    // DBus round-trip) — without a floor, a popover opened before that
    // resolves has ~0 height and reads as hugging the bar rather than
    // floating above it.
    readonly property int minHeight: 32
    readonly property int contentPaddingH: StyleTokens.space16
    // A one-line text row (clipboard, menus): the list row's title size needs
    // more than the 32 it had at 12px.
    readonly property int rowHeight: 36
    readonly property int separatorHeight: StyleTokens.borderWidth
    // Air between a menu rule and the rows either side, so a row's hover fill
    // never touches the line.
    readonly property int separatorGap: StyleTokens.space4
    readonly property int panelMotionDuration: 100
    readonly property real panelStartScale: 0.99
    readonly property int panelMotionEasing: StyleTokens.easeStandard
    readonly property int panelExitDuration: 80
    readonly property real panelExitScale: 1
    readonly property int panelExitEasing: Easing.OutQuad

    // Tray context menu — a system right-click menu, not a bar widget panel.
    // It hugs its content instead of filling panelWidth and aligns to the
    // icon's edge instead of centring on it.
    readonly property int contextMenuMinWidth: 160
    readonly property int contextMenuMaxWidth: 360
    readonly property int contextMenuRowHeight: 28
    // A system right-click menu stays compact, like every other app's menu.
    readonly property int contextMenuFontSize: StyleTokens.fontSizeSm
    readonly property int contextMenuPaddingH: StyleTokens.space12
    // A menu is a card and its rows are controls (StyleTokens' role radii);
    // the panel radius on 28px rows read as a stack of pills.
    readonly property int contextMenuRadius: StyleTokens.radiusMd
    // Appears at once, as every other app's menu does: no scale and no
    // compositor slide (the quickshell-menu layer's no_anim rule).
    readonly property real contextMenuStartScale: 1
    // Tighter than concentric: the concentric corner (contextMenuRadius less
    // `padding`, 12) read too round on a 28px row's hover fill.
    readonly property int contextMenuRowRadius: StyleTokens.radiusXs
    // Its layer rule sets only no_anim, so a menu is not xray: it blurs the
    // window it opens over, under the menu glass (StyleOverlay.menuOpacity).
    readonly property string contextMenuNamespace: "quickshell-menu"
    // Hover must rest this long before a submenu opens or closes, so a diagonal
    // move from a row toward its submenu does not cross a neighbour and swap it.
    readonly property int contextMenuSubmenuDelay: 180
    // Each menu is its own card with its own shadow; overlapped, the two
    // shadows and rims tangled into one smudged edge.
    readonly property int contextMenuSubmenuGap: StyleTokens.space4
    // The check or the submenu chevron after a label.
    readonly property int contextMenuGlyphSize: 14
    readonly property int contextMenuGlyphGap: StyleTokens.space6

    // Weather popover — the hero and stats bands are taller than a list row
    // because each holds stacked figures rather than a single line. Both are
    // sized so the stack sits centred with a full spacing step of air on either
    // side: at the previous heights the type filled the band edge to edge and
    // the separators read as walls rather than divisions.
    readonly property int weatherHeroHeight: 104
    // The current temperature is the hero's primary figure, matching the
    // oversized reading in the macOS weather menu without promoting all XL
    // typography across the shell.
    readonly property int weatherTemperatureSize: 36
    readonly property int weatherStatsHeight: 60
    readonly property int forecastRowHeight: 40
    // The forecast axis opens a group, so it carries the section gap above it.
    // Without that it reads as a caption hanging off the rule above rather than
    // the header of the rows below.
    readonly property int weatherAxisHeight: sectionHeight + sectionTopGap

    // Forecast range bar geometry
    readonly property int forecastBarHeight: 6
    readonly property int forecastBarRadius: forecastBarHeight / 2
    // "Now" marker on today's range bar — a tick that crosses the bar rather
    // than a ringed dot. Qt Quick strokes small rounded rects badly (the inner
    // edge of border.width does not antialias), so the marker is drawn as a
    // plain fill with no border and reads crisply at this size.
    readonly property int forecastMarkerWidth: 4
    readonly property int forecastMarkerHeight: 16

    // Calendar popover — 40px square day cells match Material 3's date
    // container, and the width is derived from the grid so the cells define the
    // panel rather than the reverse. That derivation currently lands on exactly
    // panelWidth, so all popovers are the same width; keep it derived so the
    // grid stays correct if a cell dimension changes.
    readonly property int calendarCellSize: 40
    // Wider inset than the shared contentPaddingH: that value is tuned for
    // full-width menu rows, but a day grid ends in circles that bulge toward
    // the border, so the outer columns need more clearance to sit inside the
    // panel rather than against it.
    readonly property int calendarPaddingH: StyleTokens.space20
    readonly property int calendarWidth: calendarCellSize * 7 + calendarPaddingH * 2
    // Day circle sits inside the cell pitch so adjacent circles never touch.
    // Leave one spacing step between each day circle and its cell edge.
    readonly property int calendarDayCircle: calendarCellSize - StyleTokens.space4
    // The weekday initials are chrome, not content — a shorter row than the day
    // cells keeps them from reading as an eighth week.
    readonly property int calendarWeekdayRowHeight: 28
    readonly property int calendarNavHeight: 44
    readonly property real calendarOtherMonthOpacity: 0.38
    // One trackpad swipe emits many wheel deltas — debounce to one month per gesture.
    readonly property int calendarWheelDebounce: 220

    // Icon-row menus (record picker): a compact tile with the glyph on top
    // and a two-line caption under it, so four options fit in one bar.
    readonly property int tileWidth: 72
    readonly property int tileHeight: 58
    readonly property int tileIconSize: StyleControl.iconSize

    // A welled tile: a destination or a primary action (More, capture) whose
    // glyph stands in its own rounded well like an app icon, so a row of them
    // reads as confident choices rather than captions. The glyph is a named
    // exception to the 24px large size: at 24 in a 56 well it read timid.
    readonly property int wellTileWellSize: 56
    readonly property int wellTileIconSize: 28
    readonly property int wellTileRadius: StyleTokens.radiusMd
    readonly property int wellTileLabelGap: StyleTokens.space6
    readonly property int wellTileLabelSize: StyleTokens.fontSizeSm
    readonly property int wellTileHeight: wellTileWellSize + wellTileLabelGap + Math.ceil(wellTileLabelSize * 1.4)

    // Shared panel chrome — the vertical rhythm every popover is built from.
    // A panel is: header, separator, then sections of rows.
    readonly property int headerHeight: 48
    // Extra air above a title only: centred in the band, a bold title sat
    // close under the panel's top edge and its weight read as top-heavy.
    readonly property int headerPaddingTop: StyleTokens.space2
    readonly property int contentPaddingV: StyleTokens.space8
    // Empty-state body under a header (adapter off, no adapter). Tall enough
    // that the panel still reads as a surface rather than a title bar.
    readonly property int emptyStateHeight: 120

    // Section labels are eyebrows, not content: a shorter band than a row, so
    // they group without competing with what they title.
    readonly property int sectionHeight: 26
    // Air above a section that follows content, so groups read as separate
    // without needing a rule between them.
    readonly property int sectionTopGap: StyleTokens.space6

    // Two-line rows (name over status) need more height than the single-line
    // menu rowHeight, and inset so the hover fill floats inside the panel
    // instead of bleeding into its border.
    // 52 rather than the 44 the rows were born at: a 14px title over a 12px
    // detail needs the air to read as a row, not as a block of text.
    readonly property int listRowHeight: 52
    // The More page's tiles (MorePage.qml). A wide tile's glyph circle fills
    // its height less this inset, as Tahoe's do, so the inset is equal round
    // the circle. Tighter than this, the circle grew wide enough to crowd a
    // label like "Clipboard" against the tile's right end.
    readonly property int morePadding: StyleTokens.space12
    // Between the circle and its label, and the room left after the label.
    readonly property int moreLabelGap: StyleTokens.space8
    // The large tile's content stands further in: it is text, not a circle.
    readonly property int moreLargePadding: StyleTokens.space16
    readonly property int moreIconSize: 24
    readonly property int moreDaySize: StyleTokens.fontSizeXl
    // Every list row's text: a title a step above body, its detail at body.
    // 12 over 11 read cramped and failed at arm's length (2026-12-07).
    readonly property int rowTitleSize: StyleTokens.fontSizeMd
    readonly property int rowDetailSize: StyleTokens.fontSizeSm
    readonly property int rowLineGap: StyleTokens.space2
    readonly property int rowGlyphGap: StyleTokens.space12
    // Every list row in every panel — Wi-Fi, Bluetooth, sound, menus, the
    // launcher — has this corner, and so does the hover that travels along it.
    // Concentric with the panel around it.
    readonly property int listRowRadius: StyleTokens.radiusPanel - listRowInset
    // The rounded-square well a row's leading glyph sits in; a connected row's well turns
    // into a chip.
    readonly property int rowGlyphWellSize: 36
    // The concentric radius alone came to 4 at this inset and read square; a
    // well takes the thumbnail floor like a picture in the same slot.
    readonly property int rowGlyphWellRadius: StyleTokens.innerRadius(listRowRadius, (listRowHeight - rowGlyphWellSize) / 2)
    readonly property int listRowInset: StyleTokens.space8
    readonly property int listRowSpacing: StyleTokens.space2
    readonly property int listMaxHeight: 300

    // A row that opens a field under its label. The field is a control rather
    // than a caption, so the row grows by a control's height plus the gap that
    // separates it from the two lines above.
    readonly property int fieldHeight: 28
    readonly property int listRowExpandedHeight: listRowHeight + fieldHeight + StyleTokens.space8

    // Sound popover — a level band above the list of devices it applies to, with
    // a segmented control choosing which domain the panel is showing. The band is
    // taller than a menu row because it stacks a label over a full-width control.
    readonly property int levelBandHeight: 52
    // The header rule has ~16px of air above it, from the title centred in a 48px
    // header. Matching that below stops the rule reading as the tab bar's own
    // underline and lets it close the header instead.
    readonly property int segmentBandPaddingTop: StyleTokens.space16
    readonly property int segmentBandPaddingBottom: StyleTokens.space8
    // A stream row carries a name line over its own slider, so it needs more than
    // the two-line device row: a slider's hit area is taller than a caption.
    readonly property int streamRowHeight: 52
    readonly property int soundBodyMaxHeight: 220

    // System monitor — wide enough for three compact meters and aligned numeric
    // process columns, while remaining a glanceable popover rather than a small
    // dashboard. The process body reserves six stable rows so polling never
    // shifts the panel or its anchor.
    readonly property int systemMonitorWidth: 380
    readonly property int systemHeaderPaddingH: StyleTokens.space12
    readonly property int systemSummaryHeight: 100
    readonly property int systemMetricHeight: 70
    readonly property int systemMeterHeight: StyleTokens.space4
    readonly property int systemProcessRowHeight: 30
    readonly property int systemProcessRowCount: 6
    readonly property int systemProcessValueWidth: 46
    readonly property int systemProcessListHeight: systemProcessRowHeight * systemProcessRowCount + StyleTokens.space8

    readonly property int systemInfoWidth: panelWidth
    readonly property int systemInfoHeroHeight: 152
    readonly property int systemInfoLabelWidth: 64
    readonly property int systemInfoLabelGap: StyleTokens.space16
    readonly property int systemInfoRowPadding: StyleTokens.space6
    // The Updates panel's status card to its first row.
    readonly property int systemInfoListGap: StyleTokens.space10

    // The Updates panel: a status card that answers "am I current?" and holds
    // the one action, then the details as label-value rows reusing the
    // system-info rhythm. The action spans the card so it reads as the card's
    // answer, not as a stray control in a corner.
    readonly property int updatesWidth: 380
    readonly property int updatesCardPadding: StyleTokens.space16
    readonly property int updatesCardRadius: StyleIsland.fillRadius
    readonly property int updatesActionHeight: 36
    readonly property int updatesActionRadius: updatesCardRadius - StyleTokens.space8
    readonly property int updatesActionGap: StyleTokens.space8

    readonly property int filledButtonPaddingH: StyleTokens.space10

    // Ghost controls have no resting fill, so their padding is invisible and
    // must overhang the content margin — otherwise their glyph sits short of
    // the edge every other element aligns to.
    readonly property int ghostPaddingH: StyleTokens.space8
    readonly property int ghostPaddingV: StyleTokens.space4
}
