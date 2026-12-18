import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The left rail: gaming workspace, this monitor's workspaces as diamonds,
// the scratchpad, and the seal at the bottom. Sits in the frame's left band.
PanelWindow {
    id: rail
    required property var modelData
    screen: modelData

    WlrLayershell.namespace: "qs-rail"
    exclusionMode: ExclusionMode.Ignore  // Frame.qml reserves the space
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
    }
    implicitWidth: Theme.frame.left

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
    readonly property bool scratchpadOpen: monitor?.lastIpcObject?.specialWorkspace?.name === "special:special"
    // The rail column itself; the rest of the band is a gap before the windows
    readonly property int railWidth: Theme.frame.left - Theme.frame.side
    readonly property var kanji: ["〇", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

    // Hyprland doesn't update monitor info when a special workspace is toggled
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial")
                Hyprland.refreshMonitors();
        }
    }

    function dispatch(cmd) {
        Quickshell.execDetached(["hyprctl", "dispatch", cmd]);
    }

    // A square turned 45°: filled or outlined
    component Diamond: Item {
        property real size: 8
        property bool filled: true
        property color color: Theme.colors.text
        width: Math.ceil(size * 1.42)
        height: width

        Rectangle {
            anchors.centerIn: parent
            width: parent.size
            height: parent.size
            rotation: 45
            antialiasing: true
            color: parent.filled ? parent.color : "transparent"
            border.width: parent.filled ? 0 : 1.2
            border.color: parent.color
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }

    // A clickable rail slot with the "active" tile behind it
    component Slot: MouseArea {
        id: slot
        property bool active: false
        property bool dim: false  // active on this monitor, but focus is elsewhere
        width: 28
        height: 26
        anchors.horizontalCenter: parent?.horizontalCenter
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Theme.colors.surfaceContainer
            border.width: 1
            border.color: Qt.alpha(Theme.colors.outlineVariant, 0.7)
            opacity: slot.active ? (slot.dim ? 0.6 : 1) : slot.containsMouse ? 0.6 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    component RailDivider: Rectangle {
        anchors.horizontalCenter: parent?.horizontalCenter
        width: 16
        height: 1
        color: Theme.colors.outlineVariant
    }

    Item {
        id: column
        width: rail.railWidth
        height: parent.height

        // Hairline between the rail and the rest of the frame
        Rectangle {
            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }
            width: 1
            color: Qt.alpha(Theme.colors.outlineVariant, 0.6)
        }

        // Gaming workspace, level with the bar (SUPER + ESC)
        Slot {
            id: games
            readonly property var wsObj: Hyprland.workspaces.values.find(w => w.name === "gaming") ?? null
            readonly property bool occupied: (wsObj?.toplevels.values.length ?? 0) > 0
            visible: Config.bar.showGaming
            anchors.horizontalCenter: undefined
            x: (column.width - width) / 2
            y: (Theme.frame.top - height) / 2
            active: wsObj !== null && rail.monitor?.activeWorkspace?.id === wsObj.id
            dim: active && Hyprland.focusedWorkspace?.id !== wsObj?.id
            onClicked: rail.dispatch('hl.dsp.focus({ workspace = "name:gaming" })')

            Icon {
                anchors.centerIn: parent
                name: "sports_esports"
                font.pixelSize: 17
                color: games.active ? Theme.colors.primary : games.occupied || games.containsMouse ? Theme.colors.text : Theme.colors.outline
            }
        }

        Column {
            id: list
            y: Theme.frame.top
            width: parent.width
            spacing: 4

            RailDivider { visible: Config.bar.showGaming }
            Item { width: 1; height: 4; visible: Config.bar.showGaming }

            // This monitor's regular workspaces
            Repeater {
                model: Hyprland.workspaces
                delegate: Slot {
                    id: ws
                    required property HyprlandWorkspace modelData
                    readonly property bool occupied: modelData.toplevels.values.length > 0
                    readonly property string style: Config.bar.workspaceStyle

                    visible: modelData.id > 0 && modelData.monitor?.name === rail.screen?.name
                    active: rail.monitor?.activeWorkspace?.id === modelData.id
                    dim: active && Hyprland.focusedWorkspace?.id !== modelData.id
                    onClicked: modelData.activate()

                    Diamond {
                        visible: ws.style !== "numbers" && ws.style !== "kanji"
                        anchors.centerIn: parent
                        size: ws.active ? 10 : 7
                        filled: ws.occupied || ws.active
                        color: ws.active ? Theme.colors.primary : ws.occupied ? Theme.colors.text : Theme.colors.outline
                    }
                    Text {
                        visible: ws.style === "numbers" || ws.style === "kanji"
                        anchors.centerIn: parent
                        text: ws.style === "kanji" && ws.modelData.id <= 10 ? rail.kanji[ws.modelData.id] : ws.modelData.id
                        color: ws.active ? Theme.colors.primary : ws.occupied ? Theme.colors.text : Theme.colors.outline
                        font.family: ws.style === "kanji" ? Theme.sealFont : Theme.monoFont
                        font.pixelSize: Theme.fontSize.small
                        font.weight: ws.active ? Font.Bold : Font.Medium
                    }
                }
            }

            Item { width: 1; height: 4; visible: Config.bar.showScratchpad }
            RailDivider { visible: Config.bar.showScratchpad }
            Item { width: 1; height: 4; visible: Config.bar.showScratchpad }

            // Scratchpad (SUPER + S)
            Slot {
                id: scratch
                readonly property var wsObj: Hyprland.workspaces.values.find(w => w.name === "special:special") ?? null
                readonly property bool occupied: (wsObj?.toplevels.values.length ?? 0) > 0
                visible: Config.bar.showScratchpad
                active: rail.scratchpadOpen
                onClicked: rail.dispatch("hl.dsp.workspace.toggle_special()")

                Icon {
                    anchors.centerIn: parent
                    name: "layers"
                    font.pixelSize: 17
                    color: scratch.active ? Theme.colors.primary : scratch.occupied || scratch.containsMouse ? Theme.colors.text : Theme.colors.outline
                }
            }
        }

        // Scroll anywhere on the rail to move between workspaces
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => rail.dispatch('hl.dsp.focus({ workspace = "' + (event.angleDelta.y > 0 ? "m-1" : "m+1") + '" })')
        }

        // The seal (hanko); click for the dashboard
        MouseArea {
            id: seal
            visible: Config.appearance.showSeal && Config.appearance.sealText !== ""
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Theme.frame.side + 6
            }
            width: 28
            height: 28
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Panels.dashboardToggle(rail.screen?.name ?? "")

            // Two characters stack in one column; up to four go in two
            // columns, read right to left like a real seal
            readonly property var chars: Array.from(Config.appearance.sealText).slice(0, 4)
            readonly property int perColumn: chars.length <= 2 ? chars.length : Math.ceil(chars.length / 2)

            Rectangle {
                anchors.fill: parent
                rotation: -4
                antialiasing: true
                radius: 6
                color: Qt.alpha(Theme.colors.primary, seal.containsMouse ? 0.16 : 0.06)
                border.width: 1.2
                border.color: Theme.colors.primary

                Row {
                    anchors.centerIn: parent
                    layoutDirection: Qt.RightToLeft
                    spacing: 0

                    Repeater {
                        model: Math.ceil(seal.chars.length / Math.max(1, seal.perColumn))
                        delegate: Text {
                            required property int index
                            text: seal.chars.slice(index * seal.perColumn, (index + 1) * seal.perColumn).join("\n")
                            color: Theme.colors.primary
                            font.family: Theme.sealFont
                            font.weight: Font.Bold
                            font.pixelSize: seal.chars.length <= 1 ? 15 : seal.chars.length <= 2 ? 10 : 9
                            lineHeight: 0.92
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
        }
    }
}
