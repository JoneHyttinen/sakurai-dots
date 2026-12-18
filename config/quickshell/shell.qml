import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

ShellRoot {
    Launcher {
        id: appLauncher
    }
    HyprSettingsWriter {}
    ClipboardPicker {}
    WallpaperPicker {
        id: appWallpaperPicker
    }
    NotificationPopups {}
    OSD {}
    SettingsWindow {
        picker: appWallpaperPicker
    }
    KeybindsWindow {}
    WindowSwitcher {}

    IpcHandler {
        target: "dock"
        function toggle(): void {
            Panels.dockForced = !Panels.dockForced;
        }
    }

    IpcHandler {
        target: "dashboard"
        function toggle(): void {
            Panels.dashboardToggle(Hyprland.focusedMonitor?.name ?? "");
        }
        // Open on a tab: overview, media, system or notifications
        function open(tab: string): void {
            Panels.dashboardShow(Hyprland.focusedMonitor?.name ?? "", tab);
        }
    }

    Variants {
        model: Quickshell.screens
        Frame {}
    }
    Variants {
        model: Quickshell.screens
        Rail {}
    }
    Variants {
        model: Quickshell.screens
        Bar {
            wallpaperPicker: appWallpaperPicker
        }
    }
    Variants {
        model: Quickshell.screens
        Dock {
            launcher: appLauncher
        }
    }
}
