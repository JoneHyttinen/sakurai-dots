# sakurai's dotfiles: Hyprland + Quickshell rice

A hand-built Hyprland rice with its own Quickshell shell, themed from the wallpaper by matugen,
shared between two machines through one Nix flake.

## Machines

| Machine | Hostname | OS | How it's managed |
|---|---|---|---|
| Desktop | (see `/etc/hostname`) | CachyOS (Arch) | Standalone Home Manager (Nix on top of pacman). Apps come from pacman/AUR, not Nix. |
| Laptop | `elitebook` | NixOS (HP EliteBook 840 G3, Intel iGPU) | NixOS flake with Home Manager as a module. Everything comes from Nix. |

Same username (`sakurai`) on both.

- Apply on the desktop: `home-manager switch --flake ~/dotfiles`
- Apply on the laptop: `sudo nixos-rebuild switch --flake ~/dotfiles#elitebook`
- `dots-sync` (in `home/common.nix`) pulls and applies on either machine.
- Flakes only see files git knows about: `git add` new files before building.

## Layout

```
flake.nix               desktop homeConfiguration + laptop nixosConfiguration
home/common.nix         shared Home Manager: links config/* into ~/.config (mkOutOfStoreSymlink)
home/desktop.nix        desktop only (targets.genericLinux)
home/laptop.nix         laptop packages
hosts/laptop/           laptop configuration.nix + hardware-configuration.nix
config/                 the actual dotfiles, linked live into ~/.config
  hypr/                 Hyprland (Lua config!), hyprlock, hypridle, scripts/setwall
  quickshell/           the shell (QML)
  matugen/              config.toml + templates/
  alacritty/ nvim/ fish/ fetch/ qt6ct/
```

`~/.config/<name>` are live links into `~/dotfiles/config/<name>`: edit the repo files directly.
Quickshell hot-reloads on save. New QML singletons sometimes need a full restart: `pkill qs; qs -d`.

## Hyprland

- **Config is Lua** (Hyprland ≥ 0.55): `config/hypr/hyprland.lua` requires `config/hypr/config/*.lua`.
  Never write old hyprlang `.conf` syntax for Hyprland itself (hyprlock/hypridle still use `.conf`).
- Lua API: `hl.config({...})`, `hl.bind(keys, dispatcher, { description = "..." })`, `hl.dsp.*`,
  `hl.exec_cmd`, `hl.on("hyprland.start", fn)`, `hl.window_rule({ match = {...}, ... })`,
  `hl.layer_rule`, `hl.gesture`, `hl.animation`, `hl.curve`.
  From a shell: `hyprctl dispatch 'hl.dsp.focus({ workspace = "name:gaming" })'`.
- Load order in `hyprland.lua`: variables → host file `config/hosts/<hostname>.lua` (fallback
  `hosts/default.lua`) → `~/.local/state/hypr/apps.lua` (default apps) → binds etc. →
  `~/.local/state/hypr/settings.lua` (from the settings window) → `pcall(require, "config.matugen")`.
- Per-machine things (monitors, LAUNCH_PREFIX, laptop touchpad/brightness binds) go in the host file.
- `config/hypr/config/matugen.lua` and `hyprlock-colors.conf` are generated: gitignored.
- Check errors with `hyprctl configerrors`.

## Theming pipeline

`setwall <image> [hex]` (`config/hypr/scripts/setwall`, linked to `~/.local/bin`):
awww wallpaper → picks scheme/mode (black-and-white detection, Auto mode follows brightness,
saved choice in `~/.local/state/theme-mode`, settings from the per-host settings JSON via jq) →
`matugen` writes every template → reloads Hyprland, GTK (dconf), KDE (`kdeglobals` colors),
Neovim (all running instances), Pywalfox, Spicetify, fetch logo.
State for the dashboard: `~/.cache/theme-state.json`.

Generated outputs are gitignored and per machine. When adding a theme for an app: add a template
in `config/matugen/templates/`, register it in `config/matugen/config.toml`, reload hook in `setwall`.
Only use color roles that stay readable in the monochrome scheme (`primary`, `secondary`,
`tertiary`, `error`, `on_surface`, `on_surface_variant`, `outline`, surfaces); the "fixed" roles go dark there.

## Quickshell structure (config/quickshell)

- `shell.qml`: creates everything; per-screen `Variants` for Frame, Rail, Bar, Dock.
- Singletons: `Theme` (colors from `~/.cache/matugen/quickshell.json`, sizes, fonts, frame),
  `Config` (settings, per machine: `settings/<hostname>.json`, shared through git),
  `Host` (hostname-keyed facts: primaryMonitor, laptop), `Panels` (one-panel-at-a-time, toggles),
  `Notifs` (notification server), `SystemStats`, `Brightness`, `Apps` (default apps, `runInTerminal`),
  `DockPins` (`~/.local/state/quickshell/dock.json`).
- Frame: `Frame.qml` paints the screen frame; panels attach to it with `FramePanel.qml`
  (Canvas; edges "top" | "bottom" | "right" | "topRight" | "rightMid" with concave fillets).
  `BarPopup.qml` is the shared popup (focus grab, `shown`/`close()`): a floating bordered panel
  under its bar item, kept clear of the screen edges (`floating: false` = old slide-out-of-frame).
  Toasts (`NotificationPopups`, `NotificationCard` with `toast: true`) and the OSD float too.
- Bar status: `StatusLabel` ("VOL 72"; `chip: true` = outlined, lit while its popup is open).
- Dashboard (`Dashboard.qml`): tabs Overview / Media / System / Notifications. Each page may set
  `property Component headerRight` for the right side of the tab bar. Building blocks: `DashCard`
  (bordered card, caption/trailing), `DashButton` (outlined, `filled`, `lit`), `Mono` (spaced mono
  caption), `ToggleTile`, `LevelRow`, `Waveform` (`mirrored` for the spectrum).
  IPC: `qs ipc call dashboard toggle` / `qs ipc call dashboard open <tab>`.
- Shared look: `Seal` (the hanko), `WorkspaceMark` (diamonds/dots/squares/rings).
- Windows: `SettingsWindow.qml` (title "Quickshell Settings") and `KeybindsWindow.qml` (title "Keybinds")
  are FloatingWindows, floated/centered by a window rule. Open them via IPC (`qs ipc call settings toggle`,
  `qs ipc call settings find <text>`). Settings pages are `SettingsSection` (mono caption + bordered card)
  of `SettingRow`s; the search finds every `SettingRow` by label/description, so new settings
  are searchable automatically. Controls: `SettingSwitch`, `SettingChoice` (segmented), `SettingSlider`.
- `HyprSettingsWriter.qml` turns settings into `~/.local/state/hypr/settings.lua` and `apps.lua`.

### Conventions and gotchas (learned the hard way)

- Every color comes from `Theme.colors.*` (`surface`, `surfaceContainer`, `surfaceContainerHigh`,
  `text`, `subtext`, `primary`, `primaryText`, `outline`, `outlineVariant`, `error`).
  QML property names can't start with `on` + capital, hence `text`/`primaryText`.
- Font sizes: `Theme.fontSize.tiny/small/body/medium/large`; fonts: `Theme.font`, `Theme.monoFont`, `Theme.serifFont`.
- Every user-facing option goes into `Config` + a settings page; never hardcode app names (use `Apps`).
- `HyprlandFocusGrab`: activate it ~50 ms after the popup is shown, or clicks inside close it.
- A `Canvas` only repaints on request: repaint on size, color and visibility changes.
- `ListView` sized from `contentHeight` stays empty; use Column + Repeater (+ Flickable for scrolling).
- Use `ScriptModel` for lists that change, so delegates aren't recreated.
- Windows closed by Hyprland can leave Quickshell's `visible` true: open with `visible = false; visible = true`.
- Drag math uses window coordinates (`mapToItem(null, ...)`), not item-local ones.
- NixOS: Qt modules beyond Quickshell's own may need `QML_IMPORT_PATH`; `~/.local/bin` isn't on PATH.

## Git

- Commit with explicit paths (`git add config/quickshell`), never a blanket `git add -A` from `~`.
- Generated/per-machine files are gitignored (matugen outputs, `config/fetch/logo.txt`, `fish_variables`).

## Current work: the restyle ("Synthesis" design)

Mockup: the "Rice Restyle Concepts" design canvas on claude.ai, artboard "6 · Synthesis (Hanko base)".

The look: a near-black frame, a **left rail** (workspaces as **diamonds**: filled = has windows,
outlined = empty, active = bigger + accent on a subtle tile; gamepad icon for the gaming workspace,
layers icon for the scratchpad; a small rotated **seal** with `Config.appearance.sealText` "桜井"
at the bottom), a **top bar of three separate islands** (radius 12, `surfaceContainer`, 1px border):
focused window | `DATE ◆ TIME` split by a line-diamond-line divider with the time on a lighter half |
status labels in JetBrains Mono (`VOL 100  NET ETH  MEM 69% ▬  3 NEW  ⚙`). One accent = matugen `primary`.
Kanji only for the seal (and optional workspace style). Subtle 1px lines, corner marks on the wallpaper.

Phases:
1. Rail, island bar, status labels, fonts, wider left frame (`frameLeft`). — **done**
2. Dashboard: floating bordered panel, mono tabs; all four tabs rebuilt from the dashboard mockups
   (Overview: clock+calendar | 6 toggles + levels | media + power; Media: big cover, serif title,
   spectrum; System: CPU/MEM/GPU graphs, network, disks, processes; Notifications: grouped cards
   in two columns). Then bar popups (tray, volume, network, notifications), toasts, OSD and the
   Settings window restyled to match. — **done**
3. Dock: rounded tiles with line icons and mono labels below; running = filled tile; no memory ring.
   Roles (icon + label) come from desktop categories (`roles`/`roleOverrides` in `Dock.qml`);
   settings: Icons line/app, Labels role/name/none. — **done**
4. Details: corner marks, softened accent glow on the focused window, popups matching the islands.
   Corner marks in `Frame.qml` (`Config.appearance.cornerMarks`); glow softened in
   `HyprSettingsWriter` (60% strength, 1.6× range, render_power 2); launcher, clipboard,
   wallpaper picker, window switcher and keybinds window restyled. — **done**

Backlog: Discord/Spotify extra dock menu entries (user may provide a reference), responsive settings
window for the laptop, Steam theming, optional persistent workspaces 1–5.
