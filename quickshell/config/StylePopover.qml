import QtQuick
import Quickshell
import qs
pragma Singleton

Singleton {
    readonly property int padding: StyleTokens.space4
    readonly property int barGap: StyleTokens.space4
    // A panel pushed against a screen edge reads as clipped rather than placed.
    // Hold it off by the same inset the bar keeps from that edge.
    readonly property int screenEdgeGap: StyleBar.margin
    readonly property int panelWidth: 376
    readonly property int headingSize: StyleTokens.fontSizePanelHeading
    readonly property int titleSize: StyleTokens.fontSizeTitle
    readonly property int captionSize: StyleTokens.fontSizeCaption
    readonly property int actionHeight: 36
    readonly property int rowInset: contentPaddingH - listRowInset
    readonly property int minWidth: 184
    // Content like the tray menu populates asynchronously (QsMenuOpener is a
    // DBus round-trip) — without a floor, a popover opened before that
    // resolves has ~0 height and reads as hugging the bar rather than
    // floating above it.
    readonly property int minHeight: 32
    readonly property int contentPaddingH: StyleTokens.space20
    readonly property int rowHeight: 44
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
    readonly property int contextMenuRadius: StyleTokens.radiusSm
    // Appears at once, as every other app's menu does: no scale and no
    // compositor slide (the quickshell-menu layer's no_anim rule).
    readonly property real contextMenuStartScale: 1
    // Concentric: the row fill sits `padding` in from the menu's edge.
    readonly property int contextMenuRowRadius: contextMenuRadius - padding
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

    readonly property int weatherHeroHeight: 96
    readonly property int weatherTemperatureSize: StyleTokens.fontSizeDisplay
    readonly property int weatherStatsHeight: 72
    readonly property int forecastRowHeight: rowHeight + StyleTokens.space4

    // Forecast range bar geometry
    readonly property int forecastBarHeight: 6
    readonly property int forecastBarRadius: forecastBarHeight / 2
    readonly property color forecastTrackFill: Qt.alpha(Colors.base04, 0.15)
    // "Now" marker on today's range bar — a tick that crosses the bar rather
    // than a ringed dot. Qt Quick strokes small rounded rects badly (the inner
    // edge of border.width does not antialias), so the marker is drawn as a
    // plain fill with no border and reads crisply at this size.
    readonly property int forecastMarkerWidth: 4
    readonly property int forecastMarkerHeight: 16

    readonly property int calendarCellSize: (panelWidth - 2 * calendarPaddingH) / 7
    readonly property int calendarPaddingH: contentPaddingH
    readonly property int calendarWidth: calendarCellSize * 7 + calendarPaddingH * 2
    // Day circle sits inside the cell pitch so adjacent circles never touch.
    // Leave one spacing step between each day circle and its cell edge.
    readonly property int calendarDayCircle: calendarCellSize - StyleTokens.space4
    // The weekday initials are chrome, not content — a shorter row than the day
    // cells keeps them from reading as an eighth week.
    readonly property int calendarWeekdayRowHeight: 36
    readonly property int calendarNavHeight: 44
    readonly property real calendarOtherMonthOpacity: 0.38
    // One trackpad swipe emits many wheel deltas — debounce to one month per gesture.
    readonly property int calendarWheelDebounce: 220

    readonly property int tileIconSize: 28

    // Shared panel chrome — the vertical rhythm every popover is built from.
    // A panel is: header, separator, then sections of rows.
    readonly property int headerHeight: 68
    readonly property int headerInset: contentPaddingH + StyleTokens.space4
    readonly property int contentPaddingV: StyleTokens.space8
    // Empty-state body under a header (adapter off, no adapter). Tall enough
    // that the panel still reads as a surface rather than a title bar.
    readonly property int emptyStateHeight: 120

    // Section labels are eyebrows, not content: a shorter band than a row, so
    // they group without competing with what they title.
    readonly property int sectionHeight: 30
    // Air above a section that follows content, so groups read as separate
    // without needing a rule between them.
    readonly property int sectionTopGap: StyleTokens.space6

    readonly property int listRowHeight: 60
    // The More page's tiles (MorePage.qml). A wide tile's glyph circle fills
    // its height less this inset, as Tahoe's do, so the inset is equal round
    // the circle. Tighter than this, the circle grew wide enough to crowd a
    // label like "Clipboard" against the tile's right end.
    readonly property int morePadding: StyleTokens.space12
    // Between the circle and its label, and the room left after the label.
    readonly property int moreLabelGap: StyleTokens.space8
    // The large tile's content stands further in: it is text, not a circle.
    readonly property int moreLargePadding: StyleTokens.space20
    readonly property int moreIconSize: 26
    readonly property int moreDaySize: StyleTokens.fontSizeXl
    readonly property int rowTitleSize: StyleTokens.fontSizeBody
    readonly property int rowDetailSize: StyleTokens.fontSizeMd
    readonly property int rowLineGap: StyleTokens.space2
    readonly property int rowGlyphGap: StyleTokens.space12
    // Every list row in every panel — Wi-Fi, Bluetooth, sound, menus, the
    // launcher — has this corner, and so does the hover that travels along it.
    // Concentric with the panel around it.
    readonly property int listRowRadius: StyleTokens.radiusPanel - listRowInset
    // The rounded-square well a row's leading glyph sits in; a connected row's well turns
    // into a chip.
    readonly property int rowGlyphWellSize: 40
    // The concentric radius alone came to 4 at this inset and read square; a
    // well takes the thumbnail floor like a picture in the same slot.
    readonly property int rowGlyphWellRadius: StyleTokens.innerRadius(listRowRadius, (listRowHeight - rowGlyphWellSize) / 2)
    readonly property int listRowInset: StyleTokens.space8
    readonly property int listRowSpacing: StyleTokens.space2
    readonly property int listMaxHeight: 300

    // A row that opens a field under its label. The field is a control rather
    // than a caption, so the row grows by a control's height plus the gap that
    // separates it from the two lines above.
    readonly property int fieldHeight: actionHeight
    readonly property int listRowExpandedHeight: listRowHeight + fieldHeight + StyleTokens.space8

    // Three stream rows occupy the same height as four device rows.
    readonly property int streamRowSpacing: StyleTokens.space3
    readonly property int streamRowHeight: 80
    readonly property int streamIconSize: 28
    readonly property int streamSliderHeight: 32
    readonly property int soundVisibleRows: 4
    readonly property int soundVisibleStreams: 3
    readonly property int captureTileHeight: 92

    // System monitor — wide enough for three compact meters and aligned numeric
    // process columns, while remaining a glanceable popover rather than a small
    // dashboard. The process body reserves six stable rows so polling never
    // shifts the panel or its anchor.
    readonly property int systemMonitorWidth: 380
    readonly property int systemHeaderPaddingH: contentPaddingH
    readonly property int systemSummaryHeight: 112
    readonly property int systemMetricHeight: 80
    readonly property int systemMeterHeight: StyleTokens.space4
    readonly property int systemProcessRowHeight: 38
    readonly property int systemProcessRowCount: 6
    readonly property int systemProcessValueWidth: 60
    readonly property int systemProcessListHeight: systemProcessRowHeight * systemProcessRowCount + StyleTokens.space8

    readonly property int systemInfoWidth: panelWidth
    readonly property int systemInfoHeroHeight: 152
    readonly property int systemInfoTitleSize: 40
    readonly property int systemInfoLabelWidth: 84
    readonly property int systemInfoLabelGap: StyleTokens.space16
    readonly property int systemInfoRowPadding: StyleTokens.space6
    readonly property int systemInfoListGap: StyleTokens.space10
    readonly property int updatesWidth: panelWidth

    readonly property int filledButtonPaddingH: StyleTokens.space12

    // Ghost controls have no resting fill, so their padding is invisible and
    // must overhang the content margin — otherwise their glyph sits short of
    // the edge every other element aligns to.
    readonly property int ghostPaddingH: StyleTokens.space8
    readonly property int ghostPaddingV: StyleTokens.space4
}
