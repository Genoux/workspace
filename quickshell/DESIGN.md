---
name: Quickshell Desktop UI
description: A compact, wallpaper-aware instrument panel for a Hyprland desktop.
typography:
  display:
    fontFamily: "Onest"
    fontSize: "48px"
    fontWeight: 300
  headline:
    fontFamily: "Onest"
    fontSize: "32px"
    fontWeight: 300
  title:
    fontFamily: "Onest"
    fontSize: "18px"
    fontWeight: 500
  body:
    fontFamily: "Onest"
    fontSize: "12px"
  label:
    fontFamily: "Onest"
    fontSize: "11px"
  mono:
    fontFamily: "JetBrainsMono Nerd Font Mono"
rounded:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
spacing:
  space1: "1px"
  space2: "2px"
  space3: "3px"
  space4: "4px"
  space6: "6px"
  space8: "8px"
  space10: "10px"
  space12: "12px"
  space16: "16px"
  space20: "20px"
components:
  bar-button:
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "4px"
    height: "24px"
  glass-surface:
    rounded: "{rounded.xl}"
    padding: "4px"
  well:
    rounded: "{rounded.md}"
  chip:
    rounded: "{rounded.sm}"
  level-bar:
    typography: "{typography.body}"
    height: "44px"
    rounded: "{rounded.md}"
  popover-pill:
    typography: "{typography.body}"
    padding: "6px 10px"
---

# Design System: Quickshell Desktop UI

## Overview

**Creative North Star: "Soft Glass"**

The shell is a frosted instrument panel, softened. Every floating thing is cut
from one sheet of wallpaper-tinted glass; inside it, controls are lighter glass
*wells*, and whatever is current is a solid light *chip*. It stays quiet over
the wallpaper, reveals detail only when requested, and gives each recurring
action the same geometry and feedback. Matugen supplies the atmosphere; one
material, concentric radii and consistent motion supply the structure.

Density is intentional. Most bar controls are roughly 24px tall and use small type, so one- to three-pixel decisions are meaningful. Reuse the existing scales and components instead of rounding values to generic web or touch-interface defaults.

**Key Characteristics:**

- One wallpaper-tinted glass material for every floating surface.
- Concentric, mostly rounded-rect geometry: 20px surfaces, 12px wells, 8px
  chips. Circles are the exception, not the vocabulary.
- Three states, three treatments: resting well, hovered well, selected chip.
- Dense but legible typography and spacing.
- Fast, reversible feedback without decorative motion.
- Shared primitives for every repeated interaction pattern.

### Source-of-truth hierarchy

1. `Colors.qml` owns palette roles. It reads them live from `colors.json`, which matugen generates on every wallpaper change; never hand-edit or commit that file.
2. `config/StyleTokens.qml` owns cross-cutting primitives: fonts, type sizes, spacing, radii, borders, opacity, and motion.
3. Domain singletons such as `StylePopover.qml` and `StyleIsland.qml` name surface-specific metrics and compose token values.
4. `components/` owns reusable rendering and interaction behavior.
5. Feature QML composes domain styles and components. A feature should contain a raw visual literal only for a genuinely unique optical or geometric adjustment, with a comment explaining why.

## Colors

The palette is dynamic. `Colors.base00` through `Colors.base0F` are generated from the current wallpaper, so this document defines semantic use rather than fixed hex values.

A new wallpaper fades in over 600ms and the palette eases to its colours in half that (`Colors.paletteFadeDuration`): as slow as the image, the shell looked a step behind it. On start and reload the palette snaps in rather than easing from the fallback. `Colors.wallpaperDarkness` (1 dark, 0 light, from the wallpaper's luminance) eases with it, for what sits on the wallpaper itself (`StyleTokens.toneColor`); the glass stays dark whatever the wallpaper.

- **Surface ramp:** `base00`–`base03` for background, surface, selection, and structural lines.
- **Content ramp:** `base04` for muted text; `base05` for normal text and icons; `base06`–`base07` for stronger emphasis.
- **Accents:** `base08`–`base0F` for semantic state and small highlights. Do not use an accent as general panel chrome.
- **Glass scale:** white overlays on the surface, from faint to strong —
  `alphaHairline` (0.06) separators, `alphaLight` (0.04) resting wells, tracks
  and hover; `alphaActive` (0.07) hovered or pressed wells. The open island's
  cards are the resting well (`StyleIsland.cardFill`), and a level's fill
  stacks a second `alphaLight` on its track, so the filled part reads one clear
  step deeper. Nothing brighter: a 20% level fill read as a lit slab. Nothing below the surface either: a recessed black
  track read as an opaque block on the translucent island.
- **Selected chip:** `StyleControl.chipFill` (`base07`) with
  `StyleControl.chipContent` (`base00`) for its glyph and text.
- **Structural hairline:** `StyleTokens.alphaHairline` and `StyleOverlay.borderSubtle` define faint internal edges.
- **Transparency:** use `StyleTokens.transparent`, not repeated transparent string or hex literals.

**The Wallpaper Leads Rule.** Never hardcode a foreground colour when a `Colors` role expresses the same intent. Literal black, white, and alpha values are reserved for masks or a documented material effect.

**The One Chip Rule.** Exactly one thing per control reads as *current*: the
selected segment, the open dock page, today's date, the connected device's
glyph, a switched-on toggle or tile, the primary transport button. It is a
solid `chipFill` shape with `chipContent` inside. Everything else is a well.
Hover never becomes a chip — it is the travelling `alphaLight` fill — so a
glance can tell "here" from "pointed at". Accents stay for semantics (error,
recording, privacy, data), never for selection.

## Typography

**Body Font:** Onest  
**Display Font:** Instrument Serif, the signature, kept for the few large moments (the rail's clock)  
**Technical Font:** JetBrainsMono Nerd Font Mono  
**Icon Font:** JetBrainsMono Nerd Font  
**Emoji Font:** Noto Color Emoji

Onest and Instrument Serif have no Arch package: both ship in `assets/fonts`, each beside its OFL licence, and reach fontconfig through `links.conf`.

The type system is compact in rows and generous in heroes. Big values go Light
— numerals carry by size, a heavy weight at 48px is a shout. Weight and colour
create hierarchy everywhere else.

### Hierarchy

- **Display** (`fontSizeDisplay`, 48px, Light): the island's hero clock.
- **Headline** (`fontSizeXl`, 32px, Light): hero values such as the weather temperature.
- **Title** (`fontSizeLg`, 18px, Medium): popover and page headers.
- **Supporting title** (`fontSizeMd`, 14px): calendar and compact secondary headings.
- **Row title** (`StylePopover.rowTitleSize`, 14px): every list and menu row's
  first line — Wi-Fi, Bluetooth, sound, power, notifications, clipboard. 12px
  titles read cramped at arm's length; system right-click menus alone stay at
  12 (`contextMenuFontSize`).
- **Body** (`fontSizeSm`, 12px): a row's detail line, controls, and ordinary content.
- **Section label** (`EyebrowLabel`, `fontSizeSm`, Medium, `base04`): sentence
  case — "Connected", "Available". Never uppercase, never tracked; a kicker
  shouting over its own list is noise.
- **Caption** (`fontSizeXs`, 11px): tile captions and metadata.

**The 11px Floor Rule.** No text renders below `fontSizeXs`. Every surface here
sits over a wallpaper, and at 10px Onest loses the stem contrast that separates
a word from a smudge — the shell can spend a pixel on legibility without
spending one on every other size. The old 11px media microcopy size folded into
this step; do not reintroduce a per-surface type size.

**The Smallest Useful Type Rule.** New text starts at `fontSizeSm`. Use `fontSizeXs` only for short metadata or structural labels, never for primary actions or long prose.

## Layout

The base spacing unit is 4px, with a numeric scale in `StyleTokens`: 1, 2, 3, 4, 6, 8, 10, 12, 16, and 20px. The sub-four steps exist for this shell's dense bar geometry; larger panel rhythm favors multiples of four.

- Ordinary controls use 4px horizontal and vertical padding from `StyleControl`.
- Popover content aligns to the 16px horizontal inset from `StylePopover`.

**The Spacing Role Rule.** The scale says which values exist; the role says
which one a gap gets. A page never picks a step by eye:

| Role | Value | Where |
|---|---|---|
| inline | 4 | inside one control: a glyph to its label |
| item | 8 | between siblings in a group: rows, tiles, buttons, cards |
| group | 16 | between groups: one section and the next |
| inset | 8 | a glass edge to the fills on it (`StyleIsland.fillInset`) |
| padding | 12 | a fill's edge to its content |

A container's padding is the same on all four sides; a header band, centred in
its own height, is the only exception. Between two items the gap is one role,
never the sum of two margins. Measured on 2026-12-06 with `rg` over
`quickshell/`: 116 direct `StyleTokens.spaceN` uses in pages and components,
the same role landing on 6 in one page and 12 in the next. This rule is what
those uses migrate to.

**The Heading Rule.** A section heading sits a group gap below what is above it
and an item gap above what it heads, so it reads as belonging to what follows.
The space above a heading is always the larger one; a rule (separator) between
sections takes the group gap on both sides, centred between them.

**The Two Inset Rule.** A popover has one inset for its header and another for
its content, and every band picks the right one.

- **Header band** — the title and its trailing control — sits on
  `contentPaddingH`.
- **Content band** — anything that carries a fill: list rows, action tiles, and
  the segment track — sits on `listRowInset`, so the fill floats inside the
  panel rather than reaching its border.
- **Text inside a fill** offsets by `contentPaddingH - listRowInset` from the
  fill's own edge, which lands it back on `contentPaddingH` from the panel and
  under the header title.

**In the island** the two insets are one: `StyleIsland.padding`, which is
`contentPaddingH`. Rows, tiles and segment tracks sit on it like the header does,
so a list is inset exactly like a grid; text inside a fill is still offset by
`contentPaddingH - listRowInset`. That single value drives every page, list and
grid; `edgeInset` (half of it) is the margin of what hugs the island's edge, the
dock and the launcher. To loosen or tighten the whole island, change
`StylePopover.contentPaddingH`.

Fills share one edge, text shares another. Insetting a segment track on
`contentPaddingH` is the easy mistake: it is content, not chrome, so it belongs
on the fill edge with the rows beneath it.
- Popover sections use named bands: header, section, row, list row, and empty state. Do not reproduce their heights in a feature.
- Use `RowLayout`/`ColumnLayout` when siblings negotiate space; use `Row`/`Column` for fixed implicit geometry.
- Optical corrections may be off-scale only when the value is local, necessary, and commented.

**The Even Box Rule.** A glyph is centred only when the margin around it splits
into whole pixels, so a box and the glyph in it share parity. `ThemedIcon`
draws its glyph at the box's parity on its own; containers keep even sizes
(the dock's tabs are 28, not the 29 the width would give, and the spare goes
to the track's ends). An odd box around an even glyph sits it half a pixel
off, which Qt rounds into a visible one-pixel lean. Measure it, do not eyeball
it: the ink box of every dock glyph sits at 0.0 from its cell's centre, except
artwork whose ink is itself an odd width.

**The One Icon Box Rule.** Every icon-only button in the bar occupies the same
square, `StyleControl.buttonWidth` x `buttonHeight`. Buttons carrying text grow
past it on content — forcing a shared width on a label pads `US` and `9:41 AM`
toward each other and reads worse than uneven boxes ever did.

- Balance comes from the floor (`Button.minimumWidth` / `minimumHeight`), not
  from per-widget padding. A glyph smaller than the standard one — an app's
  full-colour tray pixmap, which reads optically larger than a symbolic icon —
  shrinks the *icon* and keeps the *box*.
- A widget that pads its way to a different size breaks the hover-pill rhythm of
  every neighbour. Set the floor instead, and delete the padding override.
- `Button` enforces the square itself: with no label it sizes both axes from
  `iconBoxSize`, the larger of its two paddings. A ghost control pads wider
  horizontally so its glyph overhangs the content margin, and that overhang must
  not flatten the fill into a lozenge.
- Both floors track the button's own `iconSize`, not the standard one. Shrink the
  icon and the box follows it down squarely; hold the standard box by raising
  `minimumHeight`/`minimumWidth` on the widget, the way `SystemTray` does.

**The Named Metric Rule.** Feature code references the domain meaning (`StylePopover.contentPaddingH`), not merely an equivalent primitive (`StyleTokens.space16`). Domain style files are where token values acquire intent.

## Elevation & Depth

Depth is compositor blur behind one translucent material, and one soft shadow
under the panels that float free of the screen edge: COSMIC's dialog shadow,
black at 32%, 4px down, 16px blur (`StyleOverlay.shadow`). Hyprland applies blur per layer namespace; those namespaces are
load-bearing and must match `windowrules.lua`.

**One faint rim.** Every glass surface carries `StyleOverlay.edge`, a 1px
light rim at 3% (Pond's card outline, far fainter than its 10%, which read as
a frame). A compositor blur region is cut on whole pixels with no
antialiasing, so `GlassSurface` hands over its whole shape one pixel rounder,
which puts the corner steps inside the arc, under the tint. The open island's
region sits one pixel inside its outline (`BlurInset`). The island wears the
same rim as everything else: a denser one to cover its steps read as a frame.
The launcher, standing alone mid-screen, lets its rim fade toward the bottom
(`GlassSurface.rimFades`), lit from above rather than framed.

**Three materials, one tint.** Every floating surface is `GlassSurface`, filled
with the palette's background (`StyleOverlay.glassTint`) at one opacity per
kind:

- **Over windows**: popovers, notifications, the OSD, the launcher, the open
  island: `StyleOverlay.floating` (0.6). The compositor blurs the windows
  behind them, and only a fill this dense keeps a white one from glowing
  through.
- **The closed island and its pills**: `StyleOverlay.island` (0.3). They ask
  the compositor for no blur. Each sets `backdrop` and shows its own slice of
  a `WallpaperBackdrop`, the wallpaper blurred and dimmed under a special
  workspace, cut to its shape with antialiased corners. Tiled windows keep out
  of their strip, so the light tint keeps the wallpaper's colour. As the
  island opens its tint follows its height toward `floating`, and its slice
  gives way to the live blur over the first `backdropFadeRange` of growth. A
  floating window can be dragged into the strip: glass over one makes the same
  crossing (`GlassSurface.overWindow`), as `FloatingWindows` finds it, polling
  Hyprland while a floating window has focus, and every frame or so while it
  moves, since no event reports a drag.
- **The rail's cards and the panels it opens**: `StyleOverlay.railOpacity`
  (0.15) over the compositor's blur, each card's region placed by
  `RailCardBlur`. The rail draws no wallpaper of its own, and its panels do not
  thicken over windows.

The compositor's blur cannot fade: it is all there or not at all. Glass and its
blur appear together and only the content fades in; on the way out the blur
goes first. Fading glass over a blur that was already whole read as a flicker.
A `WallpaperBackdrop` is drawn by the shell, so it fades with its glass. That
makes two blur strengths: Hyprland's `decoration:blur` (size 6, 3 passes) and
`StyleOverlay.wallpaperBlurMax`, matched to it by eye; change one, retune the
other.

- `PopoverPanel` is the standard bar-attached surface; `OverlayPanel` is the
  centred one with its distinct reveal contract.
- Hyprland blurs per pixel, all or nothing, above the `quickshell-popover`
  rule's `ignore_alpha` (0.5). It sits just under the surface's 0.62 so a
  rounded corner's antialiased edge is left unblurred and blends into what is
  beside it — at 0.3 those edge pixels showed blurred backdrop and read as a
  bright rim. The shadow (0.2) stays under it, or it blurs into a rectangle.
  No `xray`: it swaps the backdrop for the wallpaper and lights the rim up
  over every window.

**Wells, not cards.** Inside a surface, structure is a lighter fill —
`alphaLight` at `radiusMd` — never another elevated surface. A well has no
shadow and no border: the now-playing card, segmented tracks, the dock track,
the search field and glyph wells are all the same fill at different sizes.
Tiles in a grid have no fill at rest — the travelling hover is their only
background, so a page of them reads as one surface, not a tray of boxes. The
exception is a welled tile (`PopoverTile.welled`), for destinations and
primary actions — the More grid and the capture modes: each glyph stands in its
own 56px `radiusMd` well like an app icon, and hover lights that well. A
short row of them (the capture modes) sets `wellSpans`, so each well fills its
column and the row reads as one set of buttons rather than glyphs adrift in
blank space. If something inside a panel needs a shadow to read,
the panel's hierarchy is wrong.

## Shapes

**The Role Radius Rule.** A corner is picked by what an element is, never by
its size or where it sits, so the same kind of element wears the same corner on
the bar, the island and every popover. The roles step inward one inset at a
time — surface 24, fill 16 (8px in), control 12 (4px in) — so the curves run
parallel wherever a control sits in a fill. Only `radiusPanel` is a number;
every other role is derived from it, so changing it rounds the whole shell
together:

- **8px (`radiusXs`):** tiny fills.
- **12px (`radiusSm`) — controls:** every button, icon or text, and its hover
  fill; tray icons, calendar days, the X, the transport. `Button` applies it
  by default: never set a radius on a button.
- **16px (`radiusMd`) — fills:** cards, tracks, tiles and welled tiles, bar
  groups, menus, and the compact island and its companions.
- **20px (`radiusLg`) — small floating cards:** notifications and the capture
  card, which would read as pills at the surface radius.
- **24px (`radiusPanel`) — surfaces:** the open island, popovers, launcher and
  gallery.
- **Circles and pills, only where nothing is pressed:** toggles, slider
  handles, counts, badges and status dots.

**The Concentric Rule.** The role steps are built concentric: a fill 8px
inside a surface is 24 − 8 = 16, a control 4px inside a fill is 16 − 4 = 12.
Anything set inside a rounded parent at another inset (dock tabs in their
track, workspace chips in the pill, art, photos, glyph wells) takes
`StyleTokens.innerRadius(parent, inset)`, the parent's radius less the gap
between their edges, derived from the container's token and never retyped, so
the two curves run parallel. List rows share `StylePopover.listRowRadius` (16)
in every panel.

Every structural stroke is `StyleTokens.borderWidth` (1px), used only for
internal rules and input outlines. Create hierarchy through alpha rather than
borders. Preserve full rounding on floating panels so all four edges read cleanly over compositor blur.

## Icons

One set, Microsoft's Fluent UI System Icons at their 20px cut, written by
`assets/icons/generate.py` from a pinned commit. Fluent draws every glyph as a
pair on one grid: Regular in `assets/icons/`, Filled in `assets/icons/filled/`.
The dock wears Filled (`IconRegistry.filled`), everything else Regular, so the
navigation reads as solid and the content as light without mixing two sets.
Transport and the record mark are Filled everywhere, since an outlined triangle
reads as hollow. Material Symbols, filled and then outlined, read too heavy and
then too generic (2026-12-07). A
theme icon is a fallback for an app's own artwork only; a shell glyph that
falls through to Adwaita draws on a 16-unit grid with padding and reads a size
smaller than its neighbours (the wired-network tab did).

**The Three Sizes Rule.** Icon size is a role, not a choice:

| Role | Size | Where |
|---|---|---|
| inline | 16 | beside text of 12 to 14px |
| control | 20 | controls, rows, the dock, the pill |
| large | 24 | tiles, app icons in the launcher |

A larger glyph is a named exception in its Style file with its reason (a
welled tile's 28 in its 56px well, a notification's app icon). The X is one size
everywhere: a 14px cross in a 24px square (`StyleControl.dismiss*`). On 2026-12-06 the
Style files held 14 distinct icon sizes.

**The Ink Balance Rule.** Two glyphs side by side at the same nominal size must
read as the same weight. Fluent balances its glyphs on the 20px grid by design,
so the generator writes them untouched; never scale one glyph alone to fix its
weight, swap it for a better-matched Fluent glyph instead.

## Components

### Buttons and icons

- Use `Button` for bar controls and ordinary icon/text actions. Set `interactive: true`; use `active` while its popover is open.
- Use `FilledButton` for text actions inside panels; `active` turns it into the
  chip.
- Icon buttons come in two sizes, so any two of them sit level: regular,
  `StyleControl.buttonWidth` × `buttonHeight` (26) with the base 18px glyph —
  bar, tray, dock, headers, calendar arrows, row and card actions — and large,
  `StyleControl.iconButtonLargeSize` (44), for the media page's transport only.
  A filled one (`FilledButton`) is the same box with a resting fill, and a
  filled text button is the same height, so a glyph and a word in a header line
  up. The X is the one smaller exception. Never size an icon button by hand.
- One hover for every small control: bare at rest, `alphaLight` under the
  pointer, in the control radius. A row of peers lets `SlidingHighlight` paint
  it; it takes the peer's radius, so the travelling fill is the same shape.
  The X (`DismissButton`) is a 14px filled cross in a 24px square. Only a control
  over an image (the hero, the capture preview) keeps its own scrim.
- An unread badge is a plain `StyleControl.badgeFill` dot, a fixed system
  blue that reads on any wallpaper.
- Use `PopoverTile` for a panel's primary actions (More, capture, the bar's
  power row): a glyph over a caption with no fill at rest, `active` as a chip. `PopoverMenu`'s
  `iconRow` is a row of them.
- Use `PopoverAction` for text menu rows.
- A list row is 52px: a 36px glyph well (`StylePopover.rowGlyphWellSize`,
  rounded by the thumbnail floor), a 14px title over a 12px detail. The
  connected or current row's well is the chip, so no row needs a trailing
  check. Wi-Fi, Bluetooth, sound devices, notifications and the power list
  share this row.
- Use `ThemedIcon` for rendered icons. Let `IconRegistry` decide between bundled SVG and Freedesktop sources.
- Hover and selection use `StyleTokens.alphaLight`, `motionFeedbackDuration`, and `easeFade`. A lone control fades that fill in place; a control standing in a run of peers does not — see The Travelling Fill.
- Disabled content uses `StyleTokens.opacityDisabled`, not a hardcoded grey.

### The Travelling Fill

**Neighbours share one hover fill, and it moves.** Wherever sibling controls sit
in a single run — bar widgets, workspace pills, list rows, menu rows, tray
icons, segmented tabs — one indicator travels between them rather than each
lighting up and going dark on its own. The movement is the meaning: a fill that
appears in place says *this one*, a fill that travels says *this one rather than
the one you were on*, which is what a row of siblings actually is.

`SlidingHighlight { run: <container> }` is the whole integration. It finds the
hovered peer itself and keeps it for `motionHoverGrace` after the pointer
leaves — long enough to cross the seam between two neighbours without blinking,
short enough that coming to rest on a title or empty space lets go.

A run need not be one flat list. Anything under `run` that reports `hovered` is
a peer; anything that does not is a grouping to look inside, so a calendar's
column of week rows works with the cells two levels down. Position is summed up
the parent chain, so a run that is centred, padded, or nested needs no help from
the call site. Declare it *before* the container so it paints behind, and in
the same coordinate space as the container's children — a `Row` or `Column`
positions every child it has, so the indicator cannot live inside one. Leave
`run` unset and drive `target` by hand for a control with a *selected* item
rather than a hovered one, as `SegmentedControl` does.

Children in a run must not paint their own hover fill. `HoverRow` clears
`hoverBackground` on its children for you; elsewhere set the row's colour to
transparent and expose `readonly property bool hovered`.

**What stays behind.** State that outlasts the pointer is not hover and one
travelling indicator cannot express it alongside hover: `Button.active` while a
popover is open, an expanded `NetworkRow`, an armed capture tile, today's date
in the calendar. Those keep their own fill, and a peer that carries one excludes
itself from the run by reporting `hovered: false`. So does anything that is not a peer — a `BarGroup` carrying its
own border, a hover-reveal strip like `RowActions` — because a fill that slides
between unrelated things claims a sequence that is not there.

Geometry uses `easeStandard` and the fade uses `easeFade`, both at
`motionFeedbackDuration`. The indicator follows a peer that resizes under it,
which bar widgets and workspace pills both do on hover.

**Two ways to break it, both by touching geometry.** The indicator's position is
a live binding; that is the whole mechanism, and both failures come from
disturbing it.

*Never assign `x` or `y` at a call site.* A run that is centred or padded sits
at an offset from the indicator's parent, and correcting for that by assigning
`x` replaces the binding that does the travelling — the fill parks at the run's
origin and never moves again. `SlidingHighlight` carries `runOffsetX`/`runOffsetY`
for exactly this, so the caller never needs to know.

*Never parent it into a container that sizes from `childrenRect`.* The
indicator's animated width becomes the container's width, which moves the run,
which moves the indicator: a loop with an animation in it, so it never settles
and burns a core indefinitely. Qt reports no binding loop for it. `BarGroup`
sizes this way, so `SystemTray` wraps its indicator and row in an `Item` sized
from the row alone. `PopoverPanel` is safe because it sizes from children's
*implicit* geometry and the indicator's implicit size is zero. When in doubt,
wrap — the same shape `HoverRow` already uses.

### Levels and continuous values

- `LevelBar` is the signature control, for volume and brightness: a 44px
  rounded slab whose fill grows over a faint track from the left — together
  they stack to the dock's tone
  edge, the label
  at the start and the value at the end in regular `fontSizeMd`, and a thin
  `base07` handle just inside the fill's leading edge. The handle fades out
  rather than cross the label or the value. No glyph — right-click is the
  level's own toggle (mute). Text never inverts: the fill is translucent, so
  one colour reads over both halves.
- `Slider` is the thin line for seek and per-app levels, where a pill would
  shout; its handle appears only on hover or scrub.
- `Button`, `FilledButton`, and `PopoverAction` are all discrete and own no scrub interaction.
- A slider's shown position is local while the pointer is down and re-syncs from its bound value only when nobody is dragging. Do not bind the handle straight to a value that round-trips through a service — the handle stutters under the cursor and snaps back on release.
- The volume OSD shows a display-only `LevelBar`.
- Track, fill, and handle read from `StyleControl.slider*` and `StyleControl.levelBar*`. The 24px pointer floor is met by the slider's hit area, not by the handle.

### Segmented views

- Use `SegmentedControl` when one popover covers several subjects that would otherwise stack into a single long scroll.
- It is not a row of `FilledButton`s: the segments share one pill track so they read as one control with a current position, and only the selected segment is the chip, travelling between positions.
- Sound device and application lists fit their current rows up to `StylePopover.soundBodyMaxHeight`; longer lists scroll. Do not reserve blank rows below a short list.
- Where a list can run past the fold, scroll the current item into view when the segment opens. A selection the reader has to hunt for is not a selection.

### Row actions

- Use `RowActions` for a list row's trailing control: one glyph that steps the row back a stage. On a connected row it disconnects, which demotes the row into the section below; on the demoted row the same glyph forgets outright.
- One button, not two. The stages are a single retreat, not a pair of choices; showing Disconnect and Forget together asks the reader to rank two destructive-looking words before deciding anything.
- Arm both stages, not just the irreversible one. A single glyph in a fixed position whose meaning tracks the row's state must cost the same everywhere — one that sometimes fires and sometimes asks cannot be learned. The glyph always asks; the word it becomes says which retreat is on offer.
- Disarm when the row changes stage underneath an armed button. The word the reader was deciding about is no longer the word the click would act on, so drop the arm rather than swap the label out from under them.
- A hover-revealed confirm keeps its word until the fade finishes, disarming from the opacity animation rather than on hover-out. Clearing on hover-out swaps the word back to the glyph at full opacity, which reads as a flicker rather than a fade.

### Popovers

- `BarPopover` owns bar-panel positioning and lifecycle.
- `ContextMenuPopup` owns immediate, edge-aligned system menus. Its distinct interaction contract is intentional.
- `PopoverPanel` owns surface chrome and reveal/dismiss animation.
- Compose content from `PopoverHeader`, `PopoverSection`, `EyebrowLabel`, `PopoverSeparator`, `PopoverMessage`, `FilledButton`, and `PopoverAction`.
- Coordinate exclusivity through `PopoverCoordinator`; do not invent feature-local click-away logic.

### Overlays, launcher, and notifications

- Centered shell surfaces use `OverlayPanel`, which opens on the island's
  easing and timing so a panel that takes over from the island moves the way
  the island does.
- Notifications reuse the shared material at `radiusLg`, put a symbolic app glyph in a rounded-square well (real images keep `radiusMd`), and pause expiry on hover rather than pretending the whole card is a button.
- The volume OSD is a glass card around a display-only `LevelBar`; the capture countdown is a rounded glass square with a Display numeral.

### Island media

- Laid out like the iPhone's expanded Now Playing: 56px art in the island's
  corner, so its radius is the island's minus the page padding (6px),
  title and artist at the same 14px (DemiBold `base07` over regular `base04`),
  the waveform beside the track, faded out when paused, a seek bar with a solid `base07` fill on an `alphaActive` track and
  times in the shell's sans with tabular figures, then the theme's transport
  glyphs bare. Play/pause stands out by size alone (32 against 20) on 44px hit
  targets; no pill track, no solid disc.
- The waveform is a full 16-bar `CavaVisualizer` beside the track, in the
  palette accent; the compact pill keeps its own four small bars. Each instance
  runs cava at exactly its bar count.
- A source with no timeline (a live stream, a browser that reports no length)
  keeps its seek row, dimmed, with `--:--` times. The page's height never
  depends on which player it shows, so switching sources never resizes the
  island.
- With more than one player, hovering the art darkens it under a list glyph;
  clicking it opens the sources page: every source as a row (art, track,
  artist, app icon), sized to its rows, with the media tab still lit. Picking
  one makes it the player and returns. Moving between them is an ordinary page
  change, out, resize, in, so nothing draws over the dock. Not page dots (a
  band of the page for nothing), not a badge on the art's corner (it stepped
  through sources a click at a time), not a segmented bar (too heavy), not a
  list inside the media page (it either grew the page under the dock or left
  empty space), not a button at the end of the transport row (a stray control).
- Every page owns the air above it: header pages centre their title in the
  header band, home and the launcher start on the 8px fill inset, the media
  page on its 16px side padding.

### Island home

- The home page opens on the wallpaper itself (`StyleTokens.wallpaperPath`,
  the file `lib/theme.sh` writes): an image card with the time bottom-left and
  the weather bottom-right, over a scrim that darkens only the lower half.
  Clicking the time opens the calendar, the weather opens the forecast.
- On a laptop the card's top-left carries the battery glyph and percentage
  in a chip styled like the wallpaper button, readable on any wallpaper; it
  turns `base08` at 20% or below. The resting island shows no battery: a
  dying one arrives as a critical notification. The glyph is the theme's own,
  one per 10% with a charging twin.
- Below it, the volume `LevelBar` and the now-playing card, all on the island's
  fill inset (`StyleIsland.fillInset`) so their edges line up with the dock
  track's. The card ends in previous, play and next as three bare theme glyphs
  sharing the travelling fill, and it stays lit while the pointer is anywhere
  on it. Clicking it goes to the source, not the media page: the player raises
  its own window (MPRIS), and the island closes.
- A notification opens the resting pill in place into a card
  (`IslandAlert`), laid out like a Live Activity: the app icon without a
  container (an image becomes a circle) on the left, a 14px DemiBold title and
  one line of body beside it, icon, text and X all centred on one line,
  equal-width capsule actions underneath, and an X
  that mirrors the icon: a 24px disc on the icon's centre line, its edge on the
  same 14px inset, always shown so it belongs to the layout rather than
  floating in the corner. A short
  card is a true capsule (`alertRadius` 32), so it never sits between capsule
  and rounded rect. It springs open on the island's own open motion, folds
  back without overshoot, and a newer notification replaces the content in
  place; hover holds it. One at a time, newest first. An open panel is never
  interrupted. Expiry, activation and the icon live in `Notifications` and
  `NotificationIcon`.
- System updates are not notifications. Their place is the More page's
  Updates entry, with a badge on More while one is pending.
- The dock rides the surface's animated bottom edge: the expanded content is
  given the morph's height, not its own, so a page change can never leave the
  dock floating above the glass or clipped below it.

### Interaction policy

- Pointer feedback and surface entry take 100ms; dismissal takes 70ms. Use `motionFeedbackDuration`, `motionEnterDuration`, and `motionExitDuration` through the owning domain style.
- Use `easeStandard` (OutCubic) for geometry and `easeFade` (Linear) for opacity and color. Reserve `easePulse` for continuous status pulses.
- Bar popovers scale as one whole panel from `panelStartScale` to 1, anchored at the bottom. Opening, tab changes, calendar navigation and tray submenus share `panelMotionDuration` and `panelMotionEasing` (currently 99% / 100ms / OutCubic). Dismissal optionally shrinks using `panelExitScale`, `panelExitEasing`, and `panelExitDuration`. A scale of 1 or duration of 0 dismisses immediately. Keep opacity steady: exit fades expose a gray background artifact over windows with this blur setup. Widget handoffs bypass the exit after the incoming frame is ready. Opening stays opaque. Do not add compositing layers or bounce.
- When switching widgets, retain the previous panel until the replacement queues its first rendered frame. Only the current panel owns the focus grab.
- Keep content and its window alive until dismissal finishes. Reset tabs and release content after the fade, and let interrupted transitions continue from their current value.
- Disable compositor animation for popovers. Keep the blur alpha threshold at 0.1 so faint shadows do not become blurred rectangular containers.
- Hover reveals wait 100ms to avoid expanding widgets while the pointer merely crosses the bar. Click actions have no reveal delay.
- Prepare widget data before opening and retain successful results during background refreshes. Cache weather and system information across shell restarts; build tray menus eagerly. Opening must not start a content fade or clear existing data.
- Do not add motion to polling, debounce, timeout, or settle timers. Cadence is behavior, not animation.
- Keep tray and media behavior aligned with the UX policies in `OVERVIEW.md` and `.cursor/rules/quickshell.mdc`.

## Known divergences

Two places do not follow the rules above. They are listed here so nobody copies them as precedent, and nobody "fixes" them without deciding to.

**The lock screen is the island.** The bar runs the session lock itself (`lock/SessionLock.qml`, reached by `system-lock` over IPC), so locking is instant and shares one clock with the island: the island closes into a padlock circle and rises `lockRaise` off its edge while the backdrop, clock and date grow out of it as a circle to the screen's corners. Nothing fades. The lock surface (`lock/LockSurface.qml`) cuts the island's live outline out of its backdrop, and with Hyprland's `session_lock_xray` the real island shows through: it draws the password dots, growing from its centre, and shakes red on a wrong password. Unlocking springs the island open and back down while the backdrop shrinks back into it; the compositor lock is released once it has. It is keyboard-only: no hover, and the pointer is hidden. `lock.qml` is the standalone fallback when the bar is not running, drawing its own circle where the island would be. Change the island's geometry and the lock follows. The clock (`SF Pro Display` Heavy, 160px) and date sit still on the backdrop and fade with it, natively rendered and in their own white-alpha palette, off the shared scales.

**The workspace overview is its own surface, not Soft Glass.** It shows real windows at screen proportions, so it reads as a wall of screens rather than a panel: a full-screen square grid with 5px gaps and square tiles that always start at workspace 1, so a tile is always the same workspace, its number in a dark circle (and its name under it, once renamed), state as a white backdrop only (faint on the current tile, fading in fully on the hovered one; no rings, no lift). Its zoom rides Hyprland's own `windows` animation (`md3_decel`, 300ms both ways) rather than the 100ms surface timings, so it moves the way windows do, done as one transform over a grid laid out once and clocked by the overview's own frames (`WindowFrameAnimation`), not Qt's shared animation timer, which judders on the 144 Hz screen. The workspace it opened from stays live; every other tile is one snapshot per opening. Only the colours come from the palette; `StyleOverview` owns the rest.

Two more things that look like duplication but are not: `BarPopover` vs `ContextMenuPopup` share ~70% of their window scaffolding but encode genuinely different UX contracts (centred widget panel vs edge-pinned system menu), and each says so in its own header comment. `PopoverPanel` vs `OverlayPanel` likewise. Leave both splits alone.

## Do's and Don'ts

### Do

- **Do** read `StyleTokens.qml`, the relevant domain `Style*.qml`, and one neighboring feature before adding UI.
- **Do** add a reusable cross-cutting value to `StyleTokens`; add a surface-specific value to its domain style singleton.
- **Do** preserve component APIs and compose primitives before creating a new component.
- **Do** comment optical exceptions, load-bearing namespaces, and unusual geometry with the reason they exist.
- **Do** validate hot-reload logs after a bounded batch of QML changes.

### Don't

- **Don't** hand-edit `colors.json`, hardcode theme foregrounds, or restart Quickshell for a wallpaper change.
- **Don't** inline spacing, radius, font-size, border-width, opacity, or common animation values in feature QML.
- **Don't** build a new `Rectangle + Text + MouseArea` when `Button`, `FilledButton`, or `PopoverAction` already owns that interaction.
- **Don't** merge `BarPopover` and `ContextMenuPopup` merely because their window scaffolding resembles each other; their positioning and motion contracts differ.
- **Don't** use generic touch-first dimensions in the bar. Match the existing dense desktop geometry.

### New-feature review checklist

- Visual values resolve through the correct token or domain style.
- Text uses an established typography role and `Colors` semantic role.
- Repeated controls use a component with consistent hover, active, and disabled feedback.
- Popover content uses the shared bands, insets, surface, and dismissal coordinator.
- Any off-scale literal is local and explains its optical or functional reason.
- Motion uses the shared duration/curve vocabulary; timers remain behavioral constants.
- The result preserves bar density, wallpaper legibility, and the established UX policies.
