pragma Singleton

import Quickshell

import QtQuick

// The single source of truth for every cross-cutting visual primitive.
//
// Domain files (StyleBar, StylePopover, StyleLauncher, ...) name *what a thing
// is* in their own vocabulary; they take *what it measures* from here. A domain
// file may only hold a raw literal when the value is genuinely unique to that
// surface and a comment says why.
Singleton {
    // The file lib/theme.sh points the wallpaper daemon at. The lock screen and
    // the island's home card both draw it.
    readonly property string wallpaperPath: Quickshell.env("HOME") + "/.local/state/dotfiles/wallpaper.jpg"

    readonly property string fontSans: "Onest"
    readonly property string fontMono: "JetBrainsMono Nerd Font Mono"
    readonly property string fontIcon: "JetBrainsMono Nerd Font"
    readonly property string fontEmoji: "Noto Color Emoji"

    readonly property int fontSizeDisplay: 48
    readonly property int fontSizeXl: 32
    readonly property int fontSizeLg: 18
    readonly property int fontSizeMd: 14
    // The floor, and the only size that moved off the original ramp: at 10px
    // eyebrows and metadata went illegible over a wallpaper. 11 is also what the
    // media strip already used, so that one-off size folded into this step
    // rather than surviving as a second name for the same pixel.
    readonly property int fontSizeSm: 12
    readonly property int fontSizeXs: 11

    // Radius is picked by role, never by size, so the same kind of element
    // wears the same corner on the bar, the island and every popover:
    // surface 20 → fill 12 → control 8, each step one inset further in.
    readonly property int radiusXs: 4
    // Controls: every button, tab, chip and hover fill.
    readonly property int radiusSm: 8
    // Fills: cards, tracks, tiles, bar groups and the compact island.
    readonly property int radiusMd: 12
    // Small floating cards: notifications and the capture card.
    readonly property int radiusLg: 16
    // Floating surfaces: island, popovers, launcher, OSD.
    readonly property int radiusPanel: 20

    // Spacing is numeric, not t-shirt sized: a bar this dense needs ten steps,
    // and Sm/Md/Lg stops being readable past four. The step IS the pixel value,
    // so `space6` never needs a lookup to review.
    //
    // space4 is the base unit — bar chrome, button padding, panel inset. Steps
    // below it exist because bar rows are ~24px tall and 1-3px is the only room
    // there is; steps above it are the 4-multiples panels are built from.
    readonly property int space1: 1
    readonly property int space2: 2
    readonly property int space3: 3
    readonly property int space4: 4
    readonly property int space6: 6
    readonly property int space8: 8
    readonly property int space10: 10
    readonly property int space12: 12
    readonly property int space16: 16
    readonly property int space20: 20

    // Every stroke in the shell is one physical pixel. There is no second
    // border weight — depth comes from alpha, not thickness.
    readonly property int borderWidth: 1

    readonly property int pollIntervalFast: 1000
    readonly property int pollIntervalNormal: 5000
    readonly property int pollIntervalSlow: 30000

    // Slow-start curves make short interactions feel delayed. Keep geometry
    // ease-out and fades linear; never animate a value derived from an animation.
    readonly property int motionFeedbackDuration: 100
    readonly property int motionEnterDuration: 100
    readonly property int motionExitDuration: 70
    readonly property int motionHoverDelay: 100
    // How long a travelling hover indicator keeps its peer after the pointer
    // leaves it. Long enough to cross the seam between two neighbours without
    // blinking, short enough that resting on a title or empty space lets go.
    readonly property int motionHoverGrace: 60
    readonly property int easeStandard: Easing.OutCubic
    readonly property int easeFade: Easing.Linear
    readonly property int easePulse: Easing.InOutSine

    readonly property color transparent: "transparent"
    // White overlays on the glass surface. Each step reads as a distinct state,
    // so move them together or neighbouring states merge.
    // Faintest: separators and recessed edges.
    readonly property color alphaHairline: Qt.rgba(1, 1, 1, 0.06)
    // The resting well: tracks, tiles, icon buttons, hover fill.
    readonly property color alphaLight: Qt.rgba(1, 1, 1, 0.05)
    // A hovered or pressed well, and a bar control whose panel is open.
    readonly property color alphaActive: Qt.rgba(1, 1, 1, 0.08)

    // Disabled is opacity, never a greyed colour — the palette is wallpaper
    // derived, so a hardcoded grey would drift out of theme on every wallpaper.
    readonly property real opacityDisabled: 0.4

    // Art and photos are read as objects: a near-square corner on a small image
    // inside a round parent looks unfinished. An image takes its concentric
    // radius but never less than a quarter of its side, capped at the panel's.
    readonly property real thumbnailRoundness: 0.25

    function thumbnailRadius(side, concentric) {
        return Math.max(concentric, Math.min(Math.round(side * thumbnailRoundness), radiusPanel))
    }

    function surfaceAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }
}
