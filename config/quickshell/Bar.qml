import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland

// The top bar: three islands. Focused window | date ◆ time | status labels.
// Workspaces live in the rail (Rail.qml).
PanelWindow {
    id: bar
    required property var modelData
    property var wallpaperPicker: null
    screen: modelData

    WlrLayershell.namespace: "qs-bar"

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.frame.top
    color: "transparent"  // the frame draws the bar's background

    // The rail's top corner shows through: only the part right of it takes clicks
    mask: Region {
        item: islands
    }

    // ── Clock ────────────────────────────────────────────
    SystemClock {
        id: clock
        precision: Config.bar.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property string timeText: Qt.formatDateTime(clock.date, Config.bar.timeFormat === "12h" ? (Config.bar.showSeconds ? "h:mm:ss AP" : "h:mm AP") : (Config.bar.showSeconds ? "HH:mm:ss" : "HH:mm"))
    readonly property string dateText: Qt.formatDateTime(clock.date, Config.bar.dateFormat).toUpperCase()

    // ── Focused window ───────────────────────────────────
    // On the focused monitor, the focused window; on the others, the window
    // last focused on the workspace they show
    readonly property bool monitorFocused: Hyprland.focusedMonitor === monitor
    readonly property var shownWorkspace: monitor?.activeWorkspace ?? null
    readonly property var activeWin: {
        if (monitorFocused)
            return Hyprland.activeToplevel;
        const addr = (shownWorkspace?.lastIpcObject?.lastwindow ?? "").replace(/^0x/, "");
        return shownWorkspace?.toplevels.values.find(t => t.address === addr) ?? null;
    }
    // Hyprland keeps the last window around after switching to an empty workspace
    readonly property bool hasWindow: activeWin !== null && activeWin.workspace !== null && activeWin.workspace?.id === shownWorkspace?.id
    readonly property string winClass: {
        const c = activeWin?.wayland?.appId || activeWin?.lastIpcObject?.class || "";
        return c.split(".").pop().toUpperCase();  // "org.kde.dolphin" → "DOLPHIN"
    }

    // "Keep awake" toggle in the dashboard
    IdleInhibitor {
        window: bar
        enabled: Panels.keepAwake
    }

    // Workspace info (lastwindow) is only fetched on request
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activewindowv2" || event.name === "closewindow" || event.name === "workspacev2")
                workspaceRefresh.restart();
        }
    }
    Timer {
        id: workspaceRefresh
        interval: 100
        onTriggered: Hyprland.refreshWorkspaces()
    }

    // The dashboard keybind opens the dashboard on the focused monitor's bar
    Connections {
        target: Panels
        function onDashboardToggle(screenName) {
            if (screenName === bar.screen?.name)
                dashboard.toggle();
        }
        function onDashboardShow(screenName, tab) {
            if (screenName === bar.screen?.name)
                dashboard.show(tab);
        }
    }

    Item {
        id: islands
        anchors {
            fill: parent
            leftMargin: Theme.frame.left
            rightMargin: Theme.frame.side
        }

        // ── Focused window ───────────────────────────────
        BarIsland {
            id: windowIsland
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: bar.hasWindow ? Theme.colors.primary : Theme.colors.outline
            }
            Text {
                id: classLabel
                anchors.verticalCenter: parent.verticalCenter
                text: bar.hasWindow ? bar.winClass : "DESKTOP"
                color: Theme.colors.outline
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.small
                font.letterSpacing: 1.5
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                // Stay clear of the clock in the middle
                width: Math.min(implicitWidth, Math.max(0, clockArea.x - 24 - windowIsland.padding * 2 - 6 - classLabel.implicitWidth - windowIsland.spacing * 2))
                elide: Text.ElideRight
                text: bar.hasWindow ? (bar.activeWin.title ?? "") : (bar.shownWorkspace?.name ?? "")
                color: Theme.colors.text
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.small
                font.letterSpacing: 0.5
            }
        }

        // ── Date ◆ time; click for the dashboard ─────────
        MouseArea {
            id: clockArea
            anchors.centerIn: parent
            width: clockIsland.width
            height: clockIsland.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dashboard.toggle()

            BarIsland {
                id: clockIsland
                padding: 0
                spacing: 0
                highlighted: dashboard.shown || clockArea.containsMouse

                // Date half
                Item {
                    visible: Config.bar.showDate
                    width: dateLabel.implicitWidth + 28
                    height: clockIsland.height

                    Text {
                        id: dateLabel
                        anchors.centerIn: parent
                        text: bar.dateText
                        color: Theme.colors.subtext
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontSize.small
                        font.letterSpacing: 1.5
                    }
                }

                // Line, diamond, line
                Item {
                    z: 1  // the diamond overlaps the time tile
                    visible: Config.bar.showDate
                    width: 1
                    height: clockIsland.height

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.colors.outlineVariant
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        rotation: 45
                        antialiasing: true
                        color: Theme.colors.primary
                    }
                }

                // Time half, on a lighter tile
                Item {
                    width: timeLabel.implicitWidth + 28
                    height: clockIsland.height

                    Rectangle {
                        id: timeBg
                        anchors {
                            fill: parent
                            margins: 1  // inside the island's border
                        }
                        radius: clockIsland.radius - 1
                        color: Theme.colors.surfaceContainerHigh
                    }
                    // Square off the corners that meet the divider
                    Rectangle {
                        visible: Config.bar.showDate
                        anchors {
                            left: timeBg.left
                            top: timeBg.top
                            bottom: timeBg.bottom
                        }
                        width: timeBg.radius
                        color: timeBg.color
                    }

                    Text {
                        id: timeLabel
                        anchors.centerIn: parent
                        text: bar.timeText
                        color: dashboard.shown ? Theme.colors.primary : Theme.colors.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontSize.body
                        font.weight: Font.Bold
                        font.letterSpacing: 1
                    }
                }
            }

            Dashboard {
                id: dashboard
                anchorItem: clockIsland
                barWindow: bar
                wallpaperPicker: bar.wallpaperPicker
            }
        }

        // ── Status labels ────────────────────────────────
        BarIsland {
            id: statusIsland
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            padding: 12
            spacing: 16

            Tray {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showTray && SystemTray.items.values.length > 0
            }
            Battery {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showBattery && present
            }
            Volume {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showVolume
            }
            Network {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showNetwork
            }

            // MEM 69% ▬
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showMemory
                spacing: 8

                StatusLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "MEM"
                    value: Math.round(SystemStats.memPercent * 100) + "%"
                    valueColor: SystemStats.memPercent > 0.9 ? Theme.colors.error : Theme.colors.text
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 4
                    radius: 2
                    color: Theme.colors.outlineVariant

                    Rectangle {
                        width: parent.width * Math.min(1, SystemStats.memPercent)
                        height: parent.height
                        radius: parent.radius
                        color: SystemStats.memPercent > 0.9 ? Theme.colors.error : Theme.colors.text
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
            }

            NotifButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: Config.bar.showNotifications
            }

            // Settings button
            MouseArea {
                id: settingsBtn
                visible: Config.bar.showSettingsButton
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.settingsOpen()

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: Theme.colors.surfaceContainerHigh
                    border.width: 1
                    border.color: settingsBtn.containsMouse ? Qt.alpha(Theme.colors.primary, 0.6) : "transparent"
                }
                Icon {
                    anchors.centerIn: parent
                    name: "tune"
                    font.pixelSize: 16
                    color: settingsBtn.containsMouse ? Theme.colors.primary : Theme.colors.text
                }
            }
        }
    }
}
