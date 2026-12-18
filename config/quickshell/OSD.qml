import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Volume and brightness indicator that slides out of the right side of the frame
PanelWindow {
    id: root
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    property string mode: "volume"  // or "brightness"
    readonly property bool isVolume: mode === "volume"
    readonly property real value: isVolume ? volume : Brightness.percent
    readonly property bool dimmed: isVolume && muted

    property bool shown: false
    property bool ready: false  // ignore the values reported while starting up

    function show(m) {
        // Popups and the dashboard already show these values
        if (!ready || Panels.current !== null) return;
        mode = m;
        const mon = Hyprland.focusedMonitor;
        screen = Quickshell.screens.find(s => s.name === mon?.name) ?? screen;
        shown = true;
        hideTimer.restart();
    }

    PwObjectTracker { objects: [root.sink] }
    onVolumeChanged: show("volume")
    onMutedChanged: show("volume")

    Connections {
        target: Brightness
        function onChangedByKey() { root.show("brightness") }
    }

    Timer { interval: 1500; running: true; onTriggered: root.ready = true }
    Timer { id: hideTimer; interval: 1500; onTriggered: root.shown = false }

    // Always mapped, just slid out of view, so it appears instantly
    anchors { right: true }
    exclusiveZone: 0  // the right band's reserved space keeps it clear of the frame
    implicitWidth: 56 + 16
    implicitHeight: 210
    color: "transparent"
    mask: Region {}  // clicks pass straight through
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-osd"

    // A floating pill: value on top, the bar, then VOL / BRI
    Rectangle {
        id: panel
        y: 0
        width: 56
        height: parent.height
        x: root.shown ? 4 : parent.width
        opacity: root.shown ? 1 : 0
        radius: 20
        color: Qt.alpha(Theme.colors.surface, 0.96)
        border.width: 1
        border.color: Theme.colors.outlineVariant
        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 200 } }

        Text {
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: 20
            }
            text: root.dimmed ? "—" : Math.round(root.value * 100)
            color: Theme.colors.text
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.body
            font.weight: Font.Bold
        }

        // Vertical bar, filled from the bottom
        Rectangle {
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: 50
                bottom: parent.bottom
                bottomMargin: 50
            }
            width: 6
            radius: 3
            color: Theme.colors.surfaceContainerHigh

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * Math.max(0, Math.min(1, root.value))
                radius: 3
                color: root.dimmed ? Theme.colors.outline : Theme.colors.primary
                Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        Mono {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 20
            }
            text: !root.isVolume ? "BRI" : root.muted ? "MUTE" : "VOL"
            color: root.dimmed ? Theme.colors.error : Theme.colors.outline
        }
    }
}
