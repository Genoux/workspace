import QtQuick
import Quickshell
import qs
pragma Singleton

Singleton {
    // The active tab moves over the track. Its label needs to stay legible on both surfaces.
    readonly property color selectionFill: Qt.alpha(Colors.base0D, 0.20)
    readonly property color selectionContent: Colors.base07
    readonly property color chipFill: Colors.base07
    readonly property color chipContent: Colors.base00
    // Icon-sized chips and wells -- dock tabs, row glyphs, calendar days -- are
    // rounded squares, not circles: a circle per row reads as a list of avatars.
    readonly property int chipRadius: StyleTokens.radiusSm

    // The unread mark is a fixed system blue, the one foreground allowed to
    // leave the palette: the wallpaper's primary comes out near white on a
    // black-and-white wallpaper and vanished against the white glyph and chip.
    readonly property color badgeFill: "#0A84FF"

    readonly property int iconSizeMd: 20
    readonly property int iconSize: 18
    readonly property int iconSizeSm: 16
    // The shell's glyphs (assets/icons) carry Fluent's built-in padding, so
    // they need no optical inset of their own.
    readonly property real symbolicIconVisualScale: 1
    readonly property int buttonPaddingHorizontal: StyleTokens.space4
    readonly property int buttonPaddingVertical: StyleTokens.space4
    readonly property int iconTextSpacing: StyleTokens.space2
    readonly property int buttonWidth: iconSize + buttonPaddingHorizontal * 2
    readonly property int buttonHeight: iconSize + buttonPaddingVertical * 2
    readonly property int iconButtonLargeSize: 44
    // Every X: a step under the bar's icon button so it stays secondary to the
    // content it closes, still square, and 24 for the WCAG 2.2 AA pointer floor.
    readonly property int dismissIconSize: 14
    readonly property int dismissSize: 24
    readonly property int dismissPadding: (dismissSize - dismissIconSize) / 2

    // Signal meter — four ascending bars read as a strength ramp rather than an
    // icon's five named buckets. Sized to stand in an icon box so it aligns
    // with the glyphs beside it in a list.
    readonly property int signalBarCount: 4
    readonly property int signalBarWidth: 3
    // Shortest bar plus one step per rung lands the tallest on iconSize - 2,
    // inside the box without touching its edge.
    readonly property int signalBarBase: 5
    readonly property int signalBarStep: 3
    readonly property int signalBarSpacing: StyleTokens.space2

    // Level slider — a track thin enough to read as a scale rather than a filled
    // bar, and a handle just wide enough to aim at. The 24px pointer floor is met
    // by the slider's hit area, not by the handle's own size.
    readonly property int sliderTrackHeight: 4
    readonly property int sliderHandleSize: 14
    readonly property int sliderHitHeight: 24
    // One wheel notch. Coarse enough that a flick crosses the range, fine enough
    // to land on a level you meant.
    readonly property real sliderStep: 0.05

    // Toggle — a real switch rather than a pill reading "On"/"Off".
    readonly property int toggleWidth: 40
    readonly property int toggleHeight: 24
    // Breathing room around the knob inside the track.
    readonly property int toggleInset: 3

    readonly property int segmentHeight: 42
    readonly property int panelTabHeight: 48
    readonly property int segmentInset: StyleTokens.space4
    readonly property int segmentMarkerHeight: StyleTokens.space2

    // Level bar -- a volume or brightness control as one glass slab, tall enough
    // to grab, with the label and value inside it.
    readonly property int levelBarHeight: 52
    readonly property int levelBarRadius: StyleTokens.radiusMd
    // The fill stacks on the track, both the resting well, so the filled part
    // reads a clear step deeper.
    readonly property color levelBarTrack: StyleTokens.alphaLight
    readonly property color levelBarFill: StyleTokens.alphaLight
    readonly property int levelBarPadding: StyleTokens.space20
    readonly property int levelBarHandleWidth: 3
    readonly property int levelBarHandleHeight: 20
    // How far inside the fill's leading edge the handle sits.
    readonly property int levelBarHandleInset: StyleTokens.space10
    // The least air the handle keeps from the label and the value.
    readonly property int levelBarHandleClearance: StyleTokens.space12
    readonly property real levelBarScrubScale: 1.15
}
