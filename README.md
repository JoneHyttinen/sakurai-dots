![Dashboard open over the desktop](./pictures/dashboard.png)

---

# sakurai-dots

Personal dotfiles and system configuration for my Linux machines: a hand-built Hyprland rice with
its own Quickshell shell, themed from the wallpaper by matugen, and shared between two machines
through one Nix flake.

| Desktop | Settings window |
|---|---|
| ![Desktop with the rail, island bar and dock](./pictures/desktopv2.png) | ![Quickshell settings window](./pictures/settings-window.png) |

## The look ("Synthesis")

The whole Quickshell setup was restyled in four phases into one consistent design:

- **Frame and left rail.** A near-black frame around the screen. Workspaces sit on a rail on the
  left as diamonds (filled = has windows, outlined = empty, active = bigger and accented), with a
  gamepad icon for the gaming workspace, a layers icon for the scratchpad and a small rotated
  hanko seal (桜井) at the bottom. Workspaces can also be drawn as dots, squares, rings, numbers or kanji.
- **Island bar.** The top bar is three separate rounded islands: the focused window,
  `DATE ◆ TIME`, and status labels in JetBrains Mono (`TRAY  VOL 100  NET ETH  MEM 74% ▬  4 NEW  ⚙`).
  Status labels are outlined chips that light up while their popup is open.
- **One accent.** Every color comes from matugen's `primary` and surface roles, so the whole shell
  follows the wallpaper, including the monochrome scheme for black-and-white wallpapers.
- **Dashboard** (`SUPER + N`): a floating bordered panel with mono tabs.
  - Overview: big serif clock and calendar, six quick toggles (Do Not Disturb, night light,
    keep awake, theme mode, microphone, wallpaper), volume/mic/per-monitor brightness levels,
    media controls and power buttons.
  - Media: big cover art, serif title and a live spectrum (cava).
  - System: CPU / memory / GPU history graphs, network, disks and top processes.
  - Notifications: grouped notification cards in two columns.
- **Bar popups, toasts and OSD** float as bordered panels under their bar item, matching the islands.
- **Dock**: rounded tiles with line icons and mono labels. Running apps get a filled tile.
  Labels are roles taken from desktop categories (WEB, TERM, CODE, FILES, MUSIC, CHAT, STEAM…),
  or the app name, or nothing.
- **Details**: corner marks on the wallpaper, a softened accent glow on the focused window, and the
  launcher, clipboard history, wallpaper picker, window switcher and keybinds window restyled to match.

## Quickshell

Everything in `config/quickshell` is my own shell, written in QML:

- **Bar, rail, frame and dock**, one per monitor.
- **Dashboard** with the four tabs above. IPC: `qs ipc call dashboard toggle`,
  `qs ipc call dashboard open <tab>`.
- **Settings window** (`SUPER + ,`): Appearance, Notifications, Dock, Bar, Wallpaper & theme,
  Hyprland, Default apps, Config and About. It has a search that finds every setting by label or
  description. Settings are saved per machine to `config/quickshell/settings/<hostname>.json`, so
  both machines keep their own settings while sharing them through git. Hyprland-related settings
  are written to `~/.local/state/hypr/settings.lua` and `apps.lua`.
- **Keybinds window** (`SUPER + K`): every bind with its description, read live from `hyprctl binds`.
- **Launcher** with file search (`SUPER + SPACE`), **clipboard history** (`SUPER + V`),
  **wallpaper picker** (`SUPER + W`), **window switcher** (`SUPER + TAB`).
- **Notification server**, toasts, volume/brightness OSD, tray, network popup with a Wi-Fi list.

## Hyprland

- The config is **Lua** (Hyprland ≥ 0.55): `config/hypr/hyprland.lua` loads `config/hypr/config/*.lua`.
- Per-machine things (monitors, launch prefix, laptop touchpad and brightness binds) live in
  `config/hypr/config/hosts/<hostname>.lua`.
- Window rules for apps like OBS, FL Studio and Android emulators; a dedicated gaming workspace;
  binds to swap all windows between workspaces.
- Hyprlock and Hypridle (still `.conf`), themed by matugen too.

## Theming

`setwall <image>` (`config/hypr/scripts/setwall`) sets the wallpaper with awww, picks a scheme
and light/dark mode (Auto follows the wallpaper's brightness; black-and-white wallpapers get a
monochrome scheme), runs matugen over every template and reloads everything:

Hyprland, Quickshell, GTK, KDE/Qt (qt6ct, `kdeglobals`), Alacritty, Neovim (all running
instances), Firefox (Pywalfox), Spotify (Spicetify), Vesktop, Hyprlock and the fastfetch logo.

Templates live in `config/matugen/templates/`. Generated outputs are gitignored and per machine.

## Machines and Nix

| Machine | OS | Managed by |
|---|---|---|
| Desktop | CachyOS (Arch) | Standalone Home Manager on top of pacman; apps come from pacman/AUR |
| Laptop (`elitebook`, HP EliteBook 840 G3) | NixOS | NixOS flake with Home Manager as a module |

- `flake.nix` defines `homeConfigurations."sakurai@cachyos-x8664"` and `nixosConfigurations."elitebook"`.
- `home/common.nix` links `config/*` into `~/.config` with out-of-store symlinks, so edits in the
  repo apply immediately and Quickshell hot-reloads on save.
- `home/desktop.nix` and `home/laptop.nix` split machine-specific behavior; `hosts/laptop/` holds
  the NixOS host configuration.

### Layout

```
flake.nix               desktop homeConfiguration + laptop nixosConfiguration
home/                   common.nix, desktop.nix, laptop.nix
hosts/laptop/           NixOS configuration + hardware configuration
config/
  hypr/                 Hyprland (Lua), hyprlock, hypridle, scripts (setwall, ...)
  quickshell/           the shell (QML)
  matugen/              config.toml + templates/
  alacritty/ nvim/ fish/ fetch/ qt6ct/
pictures/               screenshots for this README
```

### Apply

```bash
# desktop (non-NixOS)
home-manager switch --flake ~/dotfiles

# laptop (NixOS)
sudo nixos-rebuild switch --flake ~/dotfiles#elitebook

# either machine: pull and apply
dots-sync
```

Flakes only see files git knows about, so `git add` new files before building.

## AI usage

For full clarity: **this rice was built heavily with AI.** Most of the Quickshell shell
(the bar, rail, dashboard, settings window, dock, popups and the whole "Synthesis" restyle),
the Lua Hyprland config, the `setwall` theming pipeline and a lot of the Nix setup were written by
[Claude Code](https://claude.com/claude-code) from my prompts. The design mockups were also made
with Claude.

My part was directing it: deciding what I wanted, describing and iterating on the look, testing
everything on both machines, reporting what broke and choosing what to keep. Some commits carry a
`Co-Authored-By: Claude` trailer, but many AI-written changes were committed without one, so
assume any part of this repo may be AI-written. The repo's `CLAUDE.md` is the context file
Claude Code works from.
