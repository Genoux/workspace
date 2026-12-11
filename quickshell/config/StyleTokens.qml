pragma Singleton

import Quickshell

import QtQuick
import qs

// The single source of truth for every cross-cutting visual primitive.
//
// Domain files (StyleBar, StylePopover, StyleLauncher, ...) name *what a thing
// is* in their own vocabulary; they take *what it measures* from here. A domain
// file may only hold a raw literal when the value is genuinely unique to that
// surface and a comment says why.
Singleton {
    // The file bin/system-wallpaper renames each new wallpaper onto; read it
    // through Services.Wallpaper, which follows the swaps.
    readonly property string wallpaperPath: Quickshell.env("HOME") + "/.local/state/dotfiles/wallpaper.jpg"

    // Both ship with the shell (assets/fonts, OFL), since no Arch package
    // carries either, and reach fontconfig through links.conf, which serves
    // each of Onest's variable weights as a named style.
    readonly property string fontSans: "Onest"
    // The signature: a display serif kept for the few large moments (the
    // clock), against Onest everywhere else.
    readonly property string fontDisplay: "Instrument Serif"
    readonly property string fontMono: "JetBrainsMono Nerd Font Mono"

    readonly property int fontSizeDisplay: 48
    // DateLeaf: as tall as the clock's 48px beside it on the rail. Its serif
    // number reads smaller than the sans at one size, hence 26.
    readonly property int dateLeafSize: 48
    readonly property int dateLeafNumberSize: 26
    readonly property int dateLeafGap: 4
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
    // Only radiusPanel is a number: the rest are derived from it, so changing it
    // rounds the whole shell together and nested corners stay concentric.
    // Floating surfaces: island, popovers, launcher, OSD.
    readonly property int radiusPanel: 24
    // Small floating cards: notifications and the capture card.
    readonly property int radiusLg: radiusPanel - space4
    // Fills: cards, tracks, tiles, bar groups and the compact island.
    readonly property int radiusMd: radiusPanel - space8
    // Controls: every button, tab, chip and hover fill.
    readonly property int radiusSm: radiusMd - space4
    readonly property int radiusXs: radiusSm - space4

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
    // Hyprland reports no drag, so FloatingWindows watches a focused floating
    // window this often, every frame or so once it moves, until it has been
    // still for dragSettleDelay.
    readonly property int pollIntervalFloating: 250
    readonly property int pollIntervalDragging: 16
    readonly property int dragSettleDelay: 300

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
    readonly property int easeExit: Easing.InCubic
    // Hyprland's md3_decel (defaults/hypr/animations.lua), for motion that
    // keeps time with a compositor animation.
    readonly property var md3DecelCurve: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property int easeFade: Easing.Linear
    readonly property int easePulse: Easing.InOutSine

    readonly property color transparent: "transparent"
    // Overlays on the glass surface. Each step reads as a distinct state, so
    // move them together or neighbouring states merge.
    // Faintest: separators and recessed edges.
    readonly property color alphaHairline: Qt.rgba(1, 1, 1, 0.06)
    // The resting well: tracks, tiles, icon buttons, hover fill.
    readonly property color alphaLight: Qt.rgba(1, 1, 1, 0.04)
    // A hovered or pressed well, and a bar control whose panel is open.
    readonly property color alphaActive: Qt.rgba(1, 1, 1, 0.07)

    // The colour for the wallpaper's tone, blended while it changes. Only for
    // what sits on the wallpaper itself: the glass is dark whatever the
    // wallpaper, and a shade meant for a light one vanishes on it.
    function toneColor(onDark, onLight) {
        const darkness = Colors.wallpaperDarkness;
        const blend = (from, to) => from + (to - from) * darkness;
        return Qt.rgba(blend(onLight.r, onDark.r), blend(onLight.g, onDark.g), blend(onLight.b, onDark.b), blend(onLight.a, onDark.a));
    }

    // Disabled is opacity, never a greyed colour — the palette is wallpaper
    // derived, so a hardcoded grey would drift out of theme on every wallpaper.
    readonly property real opacityDisabled: 0.4

    // Concentric corners: anything set inside a rounded parent takes the
    // parent's radius less the padding between their edges, art and photos
    // included, so the two curves run parallel.
    function innerRadius(outer, inset) {
        return Math.max(0, outer - inset)
    }

    function surfaceAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }
}
