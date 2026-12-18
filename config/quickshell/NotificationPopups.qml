import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: root
    screen: Config.notifications.screen === "focused" ? (Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]) : (Quickshell.screens.find(s => s.name === Host.primaryMonitor) ?? Quickshell.screens[0])

    // A fixed, always-mapped window over the right side; only the panel
    // inside it changes size, and only the panel takes clicks
    anchors {
        top: true
        right: true
        bottom: true
    }
    exclusiveZone: 0
    implicitWidth: 360 + 16
    color: "transparent"
    mask: Region {
        item: panel.visible ? panel : null
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-notifications"

    readonly property bool hasItems: Notifs.popups.length > 0

    Item {
        id: panel
        width: parent.width
        // Fits the cards exactly; shrinks to nothing when there are none
        height: root.hasItems ? stack.implicitHeight + 20 : 0
        visible: height > 0
        Behavior on height {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        // Floating cards, a little below the bar
        Column {
            id: stack
            x: 8
            y: 10
            width: 360
            spacing: 8

            // New cards slide in from under the right edge of the frame
            add: Transition {
                NumberAnimation {
                    property: "x"
                    from: 380
                    duration: 280
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 200
                }
            }
            // Cards below move smoothly to make room, or to close a gap
            move: Transition {
                NumberAnimation {
                    property: "y"
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: ScriptModel {
                    values: Notifs.popups.map(p => p.n)
                }
                delegate: NotificationCard {
                    required property var modelData
                    notification: modelData
                    toast: true
                    timeText: Notifs.ago(modelData)
                }
            }
        }
    }
}
