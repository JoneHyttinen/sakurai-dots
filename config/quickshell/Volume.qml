import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// "VOL 72" chip on the bar. Scroll to change, click for the output popup:
// mute + slider, output devices, sound settings.
MouseArea {
    id: root
    readonly property var win: QsWindow.window
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)

    function setVolume(v) { if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(1, v)) }
    function setMuted(m) { if (sink?.audio) sink.audio.muted = m }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: popup.toggle()
    onWheel: wheel => setVolume(volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))

    PwObjectTracker { objects: [root.sink] }

    StatusLabel {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        chip: true
        open: popup.shown
        hovered: root.containsMouse
        label: "VOL"
        value: root.muted ? "MUTE" : Math.round(root.volume * 100)
        valueColor: root.muted ? Theme.colors.outline : Theme.colors.text
    }

    BarPopup {
        id: popup
        anchorItem: root
        barWindow: root.win
        contentWidth: 290

        // OUTPUT ........ 72
        Item {
            width: parent.width
            height: 18
            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: "OUTPUT"
            }
            Text {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                text: root.muted ? "MUTED" : Math.round(root.volume * 100)
                color: root.muted ? Theme.colors.error : Theme.colors.text
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.body
            }
        }

        Row {
            width: parent.width
            spacing: 12

            DashButton {
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                padding: 9
                text: "Mute"
                lit: root.muted
                onClicked: root.setMuted(!root.muted)
            }
            SliderBar {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x
                value: root.volume
                opacity: root.muted ? 0.4 : 1
                onMoved: v => root.setVolume(v)
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.colors.outlineVariant }

        Mono {
            text: "DEVICES"
        }

        Column {
            width: parent.width
            spacing: 2

            Repeater {
                model: root.sinks
                delegate: MouseArea {
                    id: dev
                    required property PwNode modelData
                    readonly property bool selected: modelData === root.sink
                    width: parent.width
                    height: 36
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData

                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: Theme.colors.surfaceContainer
                        opacity: dev.selected ? 1 : dev.containsMouse ? 0.5 : 0
                    }
                    Rectangle {
                        id: mark
                        anchors {
                            left: parent.left
                            leftMargin: 14
                            verticalCenter: parent.verticalCenter
                        }
                        width: 7
                        height: 7
                        rotation: 45
                        antialiasing: true
                        color: dev.selected ? Theme.colors.primary : "transparent"
                        border.width: dev.selected ? 0 : 1
                        border.color: Theme.colors.outline
                    }
                    Text {
                        anchors {
                            left: mark.right
                            leftMargin: 14
                            right: parent.right
                            rightMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                        elide: Text.ElideRight
                        color: dev.selected ? Theme.colors.text : Theme.colors.subtext
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize.body
                    }
                }
            }
        }

        DashButton {
            width: parent.width
            height: 34
            text: "Sound settings"
            onClicked: {
                popup.close();
                Quickshell.execDetached(["pavucontrol"]);
            }
        }
    }
}
