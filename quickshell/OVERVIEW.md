# Quickshell Bar — Codebase Overview

A multi-perspective guide to the Quickshell desktop bar of these dotfiles. This config is a **pure QML** replacement for the former AGS (Aylur's GTK Shell) bar, preserving layout, Hyprland integration, and matugen theming while dropping the TypeScript build toolchain.

**Location:** `stow/quickshell/.config/quickshell/` → symlinked to `~/.config/quickshell/`  
**Runtime:** [Quickshell](https://github.com/outfoxxed/quickshell) (Wayland layer-shell panel)  
**Desktop stack:** Hyprland compositor + matugen themes + dotfiles helper scripts

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Software Architect Perspective](#software-architect-perspective)
3. [Software Developer Perspective](#software-developer-perspective)
4. [Product Manager Perspective](#product-manager-perspective)
5. [Directory Map](#directory-map)
6. [Startup & Lifecycle](#startup--lifecycle)
7. [User Interaction Flows](#user-interaction-flows)
8. [External Integrations](#external-integrations)
9. [AGS Migration Notes](#ags-migration-notes)
10. [Actionable Insights & Open Questions](#actionable-insights--open-questions)

---

## Executive Summary

| Aspect | Detail |
|--------|--------|
| **Purpose** | Island on every monitor: a floating pill that expands into pages, or stretches into a full-width bar with workspaces, tray, window title, media, system controls |
| **Files** | ~57 QML/assets (excluding Gentle AI metadata) |
| **Entry point** | `shell.qml` — one `Island` per screen via `Variants` |
| **State model** | QML singletons under `config/` and `services/` |
| **Hyprland bridge** | All window/workspace logic delegated to Lua `actions/*` modules |
| **Theming** | matugen writes `~/.config/quickshell/colors.json` (not in git); `Colors.qml` reads it live |
| **Build** | None — edit QML, Quickshell hot-reloads |

---

## Software Architect Perspective

### System Design

The bar follows a **thin UI shell, thick platform integration** pattern. Quickshell widgets render state and capture input; Hyprland Lua modules own window management; dotfiles scripts own TUIs and system workflows.

```mermaid
flowchart TB
    subgraph Session["Hyprland Session"]
        AS[autostart.lua]
        WR[windowrules.lua]
    end

    subgraph Shell["Quickshell (~/.config/quickshell)"]
        SR[shell.qml]
        BAR[island/Island.qml × N monitors]
        W[bar/widgets/*]
        SVC[services/*]
        CFG[config/*]
        CMP[components/*]
    end

    subgraph Platform["Platform Services"]
        HL[Hyprland IPC]
        PW[Pipewire]
        MP[Mpris]
        ST[SystemTray]
        UP[UPower]
        BT[Bluetooth]
    end

    subgraph Dotfiles["Dotfiles Tooling"]
        MAT[matugen → colors.json → Colors.qml]
        SCR[~/.local/bin scripts]
        LUA[hypr/actions/*.lua]
        STATE[updates.state]
    end

    AS -->|exec quickshell| Shell
    SR --> BAR --> W
    W --> SVC & CFG & CMP
    SVC --> Platform
    W -->|ShellActions.qml| HL
    HL --> LUA
    W -->|exec/run| SCR
    MAT --> Shell
    SVC --> STATE
    WR -->|layer blur| Shell
```

### Architecture Patterns

| Pattern | Where | Rationale |
|---------|-------|-----------|
| **Singleton services** | `config/*.qml`, `services/*.qml` | Shared reactive state without a framework |
| **Module-per-folder** | `qs.bar.widgets`, `qs.services`, etc. | Quickshell auto-maps directories to imports |
| **Shell actions** | `config/ShellActions.qml` | Quickshell-native: `Hyprland.dispatch`, `workspace.activate()`, `toplevel.wayland.activate()` |
| **Generated theme** | `colors.json` outside stow, read live by the tracked `Colors.qml` | A wallpaper change recolours in place without reloading the shell |
| **Per-monitor variants** | `shell.qml` + `Hyprland.monitorFor` | Workspace/title scoping without manual monitor logic |
| **External daemon for privacy** | `privacy-monitor.sh` | Testable, low-overhead state-change signaling |

### Scalability & Extensibility

**Strengths**

- Follow [Building a widget page](DESIGN.md#building-a-widget-page) for page registration, spacing, controls and testing.
- Hyprland behavior changes stay in one Lua codebase (`actions/*`), shared conceptually with any future shell.
- Polling tiers in `Style.qml` (1s / 5s / 30s / 10min) prevent runaway subprocess churn.

**Constraints**

- No package manager or type checking — large refactors rely on manual testing.
- Tight coupling to Hyprland-specific APIs (`Quickshell.Hyprland`, `hyprctl dispatch`).
- Weather and temperature use shell/bash polling, not native bindings — fine for a personal bar, harder to scale to many instances.

---

## Software Developer Perspective

### Entry Point

```qml
// shell.qml
ShellRoot {
    Variants {
        model: Quickshell.screens
        Island { screen: modelData }
    }
}
```

Quickshell discovers config at `~/.config/quickshell/shell.qml` and instantiates one `Island` `PanelWindow` per connected screen.

### Module Map

```mermaid
graph LR
    subgraph qs.config
        Style[Style.qml]
        ShellActions[ShellActions.qml]
        IconRegistry[IconRegistry.qml]
    end

    subgraph qs.services
        Privacy[Privacy.qml]
        TrayFocus[TrayFocus.qml]
        Keyboard[Keyboard.qml]
        Network[Network.qml]
        Temperature[Temperature.qml]
        WeatherState[WeatherState.qml]
        Dotfiles[Dotfiles.qml]
    end

    subgraph qs.components
        Button[Button.qml]
        ThemedIcon[ThemedIcon.qml]
        PopoverPanel[PopoverPanel.qml]
        Primitives[Popover primitives:<br/>Header / Section / Eyebrow<br/>Separator / Message / Pill]
    end

    subgraph qs.bar.widgets
        W18[popovers and rows the island's pages reuse]
    end

    W18 --> qs.config & qs.services & qs.components
    W18 --> Colors[Colors.qml reads colors.json]
```

### Shell Actions (`config/ShellActions.qml`)

Quickshell-native action layer (pattern from [outfoxxed's shell](https://git.outfoxxed.me/outfoxxed/nixnew/src/branch/master/modules/user/modules/quickshell/shell)):

| Function | Mechanism |
|----------|-----------|
| `launchOrFocus(appId, cmd, fallback?)` | `toplevel.wayland.activate()` or `execDetached` / `launch-or-focus` for TUIs |
| `focusWindow(selector)` | `Hyprland.dispatch` → Lua `hl.dsp.focus` |
| `switchWorkspace(workspace)` | `HyprlandWorkspace.activate()` + `closeVisibleSpecial()` via dispatch |
| `run(command)` | `Quickshell.execDetached` |

No `hyprctl` subprocess bridge — uses Quickshell's built-in Hyprland IPC.

### Service Responsibilities

| Service | Mechanism | Output |
|---------|-----------|--------|
| `Privacy` | Long-running `privacy-monitor.sh` process | `webcam`, `mic`, `recording`, `paused`, `screenShared` |
| `TrayFocus` | Tray click handler | activate → MPRIS raise → Hyprland window focus |
| `Keyboard` | `hyprctl devices -j` + IPC events | Current layout; toggles via `system-switch-keyboard` |
| `Network` | `ip route get 8.8.8.8` poll | Default route interface for icon state |
| `Temperature` | hwmon / nvidia-smi bash poll | CPU/GPU average °C |
| `WeatherState` | curl wttr.in | Temp + condition for `$WEATHER_CITY` |
| `Dotfiles` | `FileView` on `updates.state` | `updatesAvailable` badge |

### Polling & Timing (`config/Style.qml`)

| Constant | Interval | Used by |
|----------|----------|---------|
| `pollIntervalFast` | 1s | Keyboard fallback |
| `pollIntervalNormal` | 5s | Network |
| `pollIntervalSlow` | 30s | Temperature |
| (WeatherState) | 10 min | Weather |

### Icon Strategy (`config/IconRegistry.qml`)

- **First-party shell symbols** — semantic MacTahoe names resolved through `Quickshell.iconPath()`
- **Application and tray artwork** — application-owned names from the same Freedesktop lookup
- `ThemedIcon.qml` gives symbolic assets a shared optical inset while leaving application artwork full-size

Freedesktop lookup depends on `QT_QPA_PLATFORMTHEME=gtk3`, which reaches Quickshell only when Hyprland spawns it. Restart via `hyprctl dispatch 'hl.dsp.exec_cmd("quickshell")'` or theme icons all resolve to `image-missing`.

### Key Implementation Conventions

1. **PascalCase** QML filenames matching component types
2. **`bar/widgets/` naming:** domain name for controls (`Volume`, `Clock`); compound name for composites (`MediaPlayer`, `MoreMenu`) — no `Button` suffix; qualify services as `Services.Network` when names collide
3. **`pragma Singleton`** for shared config/services
4. **`Colors.base00`–`base0F`** base16 slots from matugen (same as AGS)
5. **Process patterns:** long-running (`Privacy`) vs one-shot polls vs `FileView` watches
6. **Popover panels** compose the `components/` primitives and take every metric from `config/StylePopover.qml` — see the Popover Composition section of `.cursor/rules/quickshell.mdc`
7. **No README in repo by default** — this file is the onboarding doc for the shell config

### Dependencies

**Arch packages:** `quickshell`, `cava`, `impala`  
**Quickshell modules:** `Hyprland`, `Wayland`, `Widgets`, `Io`, `Bluetooth`, `Networking`, `Services.Mpris`, `Services.SystemTray`, `Services.Pipewire`, `Services.UPower`  
**Generated:** `~/.config/quickshell/colors.json` (`Colors.qml` falls back to a built-in palette without it)

### Developer Workflow

```bash
# Link config
dotfiles config link quickshell

# Restart (must inherit the session env for icon theming)
hyprctl dispatch 'hl.dsp.exec_cmd("quickshell")'

# Edit QML — Quickshell hot-reloads
# Theme change — matugen rewrites colors.json; Colors.qml recolours the shell live
```

---

## Product Manager Perspective

### What the User Gets

A **always-visible bottom bar** on every monitor that surfaces desktop state and opens the right tool with one click — without leaving the Hyprland workflow.

### Feature Inventory

| Feature | User value | Primary interaction |
|---------|------------|---------------------|
| **Workspaces** | See and switch virtual desktops per monitor | Click pill → switch workspace |
| **System tray** | Background apps (Discord, Nextcloud, etc.) | Left/right: focus app; middle: menu |
| **Window title** | Context for focused window | Read-only; shows app icon + title |
| **Media player** | Control music without switching windows | Hover for controls; scroll title |
| **Volume** | Adjust audio | Opens the volume popover |
| **Network** | Wi-Fi/Ethernet status | Opens impala |
| **Bluetooth** | Adapter state | Opens the Bluetooth popover |
| **Screen record** | Start/stop recording | Toggles `system-screenrecord` |
| **Keyboard layout** | See/toggle layout | Opens layout switcher |
| **Battery** | Charge state | Opens battop |
| **Weather** | Local conditions | Opens gnome-weather |
| **System temp** | CPU/GPU heat | Opens btop |
| **Clock** | Date/time | Opens gnome-calendar |
| **System info** | Machine stats | Opens fastfetch via system-info |
| **System menu** | Power/session actions | Quickshell power menu |
| **Dotfiles** | Config/package management | launch-dotfiles-menu; badge when updates pending |

### User Flows

#### Tray click (primary UX policy)

```mermaid
sequenceDiagram
    participant U as User
    participant T as SystemTray
    participant TF as TrayFocus
    participant TR as Tray Item
    participant MP as MPRIS
    participant HL as Hyprland

    U->>T: Left/right click tray icon
    T->>TF: activate(item)
    TF->>TR: activate()
    TF->>MP: tryRaiseMprisPlayer (fuzzy match)
    alt MPRIS match
        MP-->>U: Player window raised
    else No MPRIS
        TF->>HL: focusMatchingWindow (class/title tokens)
        HL-->>U: Window focused
    end

    U->>T: Middle click
    T->>TR: secondaryActivate() → context menu
```

#### Media player selection

The bar does **not** follow Hyprland window focus for which player to show. User interaction (play/pause/skip/raise) sets `explicitPlayerKey`; otherwise playing → first active → first registered player.

This prevents jarring player switches when focusing unrelated windows — a deliberate UX choice carried from AGS.

#### Workspace switching

Click workspace pill → `ShellActions.switchWorkspace(modelData)` → `workspace.activate()` + close special workspaces.

### Alignment with Desktop Goals

| Goal | How the bar supports it |
|------|-------------------------|
| **Modular Hyprland config** | Shell never owns window rules — only dispatches to Lua |
| **Matugen-driven theming** | Shared base16 palette with GTK/Hypr/terminal |
| **Script-first TUIs** | Volume, network, dotfiles menus reuse `~/.local/bin` helpers |
| **Minimal moving parts** | No npm build; QML edits reload live |

### Known Product Gaps vs AGS

| Missing in Quickshell | Impact |
|-----------------------|--------|
| calcurse clock action | Clock opens gnome-calendar instead of calcurse |

---

## Directory Map

```
.config/quickshell/
├── shell.qml                 # Entry: Variants → Island per screen
├── Colors.qml                # reads matugen's colors.json live
├── bar/
│   └── widgets/              # popovers and rows the island's pages reuse
├── island/                   # Island.qml: pill and pages
├── components/               # IconButton, Pill, CavaVisualizer, …
├── config/                   # Style, ShellActions, IconRegistry singletons
├── services/                 # Privacy, TrayFocus, Network, … singletons
├── notifications/            # NotificationIcon
├── osd/                      # VolumeOsdWindow (hardware key feedback)
├── launcher/                 # LauncherPanel, LauncherWindow
└── assets/
    ├── icons/                # 22 bundled SVG overrides
    └── scripts/
        └── privacy-monitor.sh
```

**Related dotfiles paths (outside stow package):**

| Path | Role |
|------|------|
| `stow/matugen/.../quickshell-colors.qml` | matugen template |
| `stow/hypr/.../autostart.lua` | Starts quickshell on session start |
| `stow/hypr/.../windowrules.lua` | Layer blur for `quickshell` namespace |
| `lib/config.sh` | Stow link + symlink cleanup for quickshell |
| `lib/theme.sh` | Ensures `colors.json` exists on link |

---

## Startup & Lifecycle

```mermaid
sequenceDiagram
    participant H as Hyprland
    participant AS as autostart.lua
    participant SD as systemd --user
    participant QS as quickshell
    participant MAT as matugen

    H->>AS: hyprland.start
    AS->>SD: import-environment + start desktop services
    AS->>QS: exec quickshell (direct, not via systemd)
    QS->>QS: Load shell.qml
    QS->>QS: Island × screen count

    Note over MAT,QS: On dotfiles config link
    MAT->>QS: Write colors.json (read live)
    QS->>QS: Hot-reload theme

    H->>AS: hyprland.shutdown
    AS->>SD: stop desktop + portal services
```

---

## User Interaction Flows

### Agent

Press **Super+I** to open Agent. Choose the provider icon in the header to switch providers or models. Claude, Codex and Gemini use the provider default when the model ID is blank. Ollama lists local models.

Each provider and model has a separate conversation. Switching back restores the chat while the agent is running. Use the compose icon and confirm **Start new chat** to reset that conversation for all connected clients. Restarting the agent clears the visible transcripts.

### Chezmoi

Open **More → Chezmoi** using the house with a keyhole. First-time users choose GitHub, an HTTPS URL or a local folder. Sign-in, source review and confirmation happen in a terminal. Only connect a source you trust. Its templates can run commands during a check.

**Connection settings** shows the current source. From there, open the saved folder, edit Chezmoi’s configuration or change sources. The switch wizard preserves the previous folder, backs up an existing TOML configuration and changes only its source location. Linked and other configuration formats require a manual edit.

**Review changes** compares device files with saved settings. **Check online** compares the saved repository with its upstream or the single remote’s default branch. An unfamiliar revision needs a history review before its direction can be determined. In the terminal, fetch to review, then type `UPDATE` only if you want to advance a clean saved copy to the reviewed revision. Local edits and diverged histories require separate review. Reopen Chezmoi to approve individual device changes. The widget never pushes to the remote.

## External Integrations

| Integration | Config / Code | Notes |
|-------------|---------------|-------|
| **Hyprland layer blur** | `windowrules.lua` — namespace `^(quickshell)$` | Frosted-glass bar intent |
| **Session env** | `env.lua` — `WEATHER_CITY` | Imported into systemd session |
| **Theme** | matugen `[templates.quickshell]` | Output: `~/.config/quickshell/colors.json` |
| **Dotfiles updates badge** | `~/.local/state/dotfiles/updates.state` | `UPDATES_AVAILABLE=true` |
| **Cava** | Inline config in `CavaVisualizer.qml` | Subprocess when media playing |

---

## AGS Migration Notes

Quickshell is positioned as a **parity replacement**, not a redesign:

| Area | AGS | Quickshell |
|------|-----|------------|
| Language | TypeScript + SCSS | QML only |
| Build | pnpm | None |
| Bar layout | `widget/Bar.tsx` | `island/Island.qml` |
| Hyprland bridge | `services/hyprland.ts` | `config/ShellActions.qml` |
| Tray focus | `widget/systemtray/service.ts` | `services/TrayFocus.qml` |
| Media selection | explicit player key | Same policy in `services/MediaPlayers.qml` |
| Layer namespace | `ags-bar` | `quickshell` (framework default) |
| Systemd | `ags.service` in stow | Quickshell starts via exec in `autostart.lua`, not a service unit |

---

## Actionable Insights & Open Questions

### Recommended next steps

1. **Retire or document `ags.service`** if migration is complete — avoid confusion from a stale unit for the old shell.

2. **Weather reliability** — wttr.in is convenient but rate-limited; consider Open-Meteo or a local cache if fetches fail often.

3. **Temperature polling** — 30s bash hwmon scrape works; native sensors API would reduce subprocess overhead if Quickshell adds bindings.

### Questions for further refinement

| Question | Why it matters |
|----------|----------------|
| Should clock open calcurse again (AGS behavior) or stay on gnome-calendar? | Calendar workflow preference |
| Should `libastal-cava-git` be removed from AUR manifest if unused? | Package list hygiene |
| Multi-instance: need `instanceName` if running dev + prod configs? | Quickshell supports named instances |

### Testing checklist for new contributors

- [ ] Bar appears on all monitors after Hyprland login
- [ ] Workspace pills filter correctly per monitor
- [ ] Tray left-click focuses app; middle-click opens menu
- [ ] Media player sticks to explicitly selected source after interaction
- [ ] Colours update after a wallpaper/matugen run with no shell reload
- [ ] Dotfiles button shows badge when `UPDATES_AVAILABLE=true`
- [ ] Layer blur applies to bar (check `hyprctl layers`)

---

*Generated from multi-perspective codebase analysis.*
