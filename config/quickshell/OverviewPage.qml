import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Widgets

// Dashboard overview: three columns of bordered cards.
// Clock + calendar | six toggles + levels | media + power.
Item {
    id: page
    property var dashboard: null        // closed after actions
    property var wallpaperPicker: null
    property var targetScreen: null
    property bool active: false         // showing; runs the waveform

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false

    // Right of the tab bar: the keybind that opens this
    property Component headerRight: Component {
        Mono {
            text: "SUPER + N"
        }
    }

    // Spotify reports cover art at an address that doesn't serve the image
    function artUrl(url) {
        if (!url)
            return "";
        return url.replace("https://open.spotify.com/image/", "https://i.scdn.co/image/");
    }

    implicitHeight: content.implicitHeight
    onVisibleChanged: if (visible)
        Brightness.refresh()
    onActiveChanged: if (!active)
        cal.reset()

    PwObjectTracker {
        objects: [page.sink, page.source]
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Live waveform levels from cava, while something plays and this page shows
    property var levels: []
    Process {
        running: page.active && page.playing && Config.performance.visualizer
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/quickshell/cava.conf"]
        stdout: SplitParser {
            onRead: data => page.levels = data.split(";").filter(s => s !== "").map(n => Number(n) / 100)
        }
        onRunningChanged: if (!running)
            page.levels = []
    }

    Row {
        id: content
        width: parent.width
        spacing: 15
        readonly property real leftWidth: Math.round((width - spacing * 2) * 0.345)
        readonly property real midWidth: Math.round((width - spacing * 2) * 0.395)
        readonly property real rightWidth: width - leftWidth - midWidth - spacing * 2

        // ── Clock and calendar ───────────────────────────
        DashCard {
            width: content.leftWidth
            height: Math.max(implicitHeight, midCol.implicitHeight, rightCol.implicitHeight)
            spacing: 14

            Item {
                width: parent.width
                height: clockCol.implicitHeight

                Column {
                    id: clockCol
                    spacing: 2

                    Text {
                        text: Qt.formatDateTime(clock.date, Config.bar.timeFormat === "12h" ? "h:mm" : "HH:mm")
                        color: Theme.colors.text
                        font.family: Theme.serifFont
                        font.pixelSize: Math.round(52 * Theme.fontScale)
                        font.weight: Font.Medium
                    }

                    // Today's date, or the month being browsed (click to come back)
                    MouseArea {
                        width: dateLine.implicitWidth
                        height: dateLine.implicitHeight
                        enabled: !cal.isCurrent
                        cursorShape: cal.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: cal.reset()

                        Mono {
                            id: dateLine
                            text: cal.isCurrent ? Qt.formatDateTime(clock.date, "dddd · d MMMM").toUpperCase() : "◆ " + Qt.formatDate(cal.shown, "MMMM yyyy").toUpperCase() + " · BACK"
                            color: cal.isCurrent ? Theme.colors.subtext : Theme.colors.primary
                        }
                    }
                    Item {
                        width: 1
                        height: 12
                    }
                    // How much of the day has gone
                    Rectangle {
                        width: 48
                        height: 2
                        radius: 1
                        color: Theme.colors.outlineVariant

                        Rectangle {
                            width: parent.width * ((clock.date.getHours() * 60 + clock.date.getMinutes()) / 1440)
                            height: parent.height
                            radius: 1
                            color: Theme.colors.primary
                        }
                    }
                }

                Row {
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        bottomMargin: 14
                    }
                    spacing: 6

                    DashButton {
                        width: 26
                        height: 24
                        icon: "chevron_left"
                        iconSize: 16
                        onClicked: cal.shiftMonth(-1)
                    }
                    DashButton {
                        width: 26
                        height: 24
                        icon: "chevron_right"
                        iconSize: 16
                        onClicked: cal.shiftMonth(1)
                    }
                }
            }

            Calendar {
                id: cal
                width: parent.width
                today: clock.date
            }
        }

        // ── Toggles and levels ───────────────────────────
        Column {
            id: midCol
            width: content.midWidth
            spacing: 9

            Grid {
                id: toggles
                width: parent.width
                columns: 2
                spacing: 9
                readonly property real tileWidth: (width - spacing) / 2
                readonly property bool micMuted: page.source?.audio?.muted ?? true

                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Focus"
                    label: "Do Not Disturb"
                    active: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Night"
                    label: "Night light"
                    active: Panels.nightLight
                    onClicked: Panels.nightLight = !Panels.nightLight
                }
                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Awake"
                    label: "Keep awake"
                    active: Panels.keepAwake
                    onClicked: Panels.keepAwake = !Panels.keepAwake
                }
                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Theme"
                    label: Theme.dark ? "Dark mode" : "Light mode"
                    active: Theme.dark
                    onClicked: Theme.toggleMode()
                }
                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Mic"
                    label: "Microphone"
                    active: !toggles.micMuted
                    onClicked: if (page.source?.audio)
                        page.source.audio.muted = !toggles.micMuted
                }
                ToggleTile {
                    width: toggles.tileWidth
                    caption: "Wall"
                    label: "Wallpaper…"
                    onClicked: {
                        page.dashboard?.close();
                        page.wallpaperPicker?.open(page.targetScreen);
                    }
                }
            }

            Item {
                width: 1
                height: 6
            }

            DashCard {
                width: parent.width
                padding: 16
                spacing: 6

                LevelRow {
                    width: parent.width
                    label: "VOL"
                    value: page.sink?.audio?.volume ?? 0
                    muted: page.sink?.audio?.muted ?? false
                    onMoved: v => {
                        if (page.sink?.audio)
                            page.sink.audio.volume = v;
                    }
                    onToggled: if (page.sink?.audio)
                        page.sink.audio.muted = !page.sink.audio.muted
                }
                LevelRow {
                    width: parent.width
                    label: "MIC"
                    value: page.source?.audio?.volume ?? 0
                    muted: page.source?.audio?.muted ?? false
                    onMoved: v => {
                        if (page.source?.audio)
                            page.source.audio.volume = v;
                    }
                    onToggled: if (page.source?.audio)
                        page.source.audio.muted = !page.source.audio.muted
                }
                // Screen brightness: laptop backlight and DDC/CI monitors.
                // With several, each is labelled by its connector ("DP-1").
                Repeater {
                    model: Brightness.outputs
                    delegate: LevelRow {
                        required property var modelData
                        width: parent.width
                        mutable: false
                        label: Brightness.outputs.length > 1 ? String(modelData.label).split("·").pop().trim().toUpperCase() : "BRI"
                        value: modelData.percent
                        onMoved: v => modelData.set(v)
                    }
                }
            }
        }

        // ── Media and power ──────────────────────────────
        Column {
            id: rightCol
            width: content.rightWidth
            spacing: 15

            DashCard {
                width: parent.width
                padding: 14
                spacing: 12

                // Nothing playing
                Item {
                    visible: page.player === null
                    width: parent.width
                    height: 110

                    Mono {
                        anchors.centerIn: parent
                        text: "◆ NOTHING PLAYING"
                    }
                }

                Row {
                    visible: page.player !== null
                    width: parent.width
                    spacing: 12

                    ClippingRectangle {
                        width: 52
                        height: 52
                        radius: 10
                        color: Theme.colors.surfaceContainerHigh

                        Image {
                            id: artImage
                            anchors.fill: parent
                            source: page.artUrl(page.player?.trackArtUrl)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: artImage.status !== Image.Ready
                            name: "music_note"
                            font.pixelSize: 22
                            color: Theme.colors.subtext
                        }
                        // Click the cover to jump to the player's window
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                page.dashboard?.close();
                                MediaFocus.focus(page.player);
                            }
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 64
                        spacing: 4

                        Text {
                            width: parent.width
                            text: page.player?.trackTitle || "Unknown title"
                            elide: Text.ElideRight
                            color: Theme.colors.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize.medium
                            font.weight: Font.Medium
                        }
                        Mono {
                            width: parent.width
                            elide: Text.ElideRight
                            text: [page.player?.trackArtist, page.player?.identity].filter(s => s).join(" · ").toUpperCase()
                        }
                    }
                }

                Waveform {
                    visible: page.player !== null
                    width: parent.width
                    height: 16
                    barWidth: 4
                    count: Math.max(8, Math.floor((parent.width + 3) / 7))
                    levels: page.levels
                    seed: (page.player?.trackTitle ?? "") + (page.player?.trackArtist ?? "")
                }

                Row {
                    visible: page.player !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    DashButton {
                        width: 34
                        height: 34
                        icon: "skip_previous"
                        onClicked: page.player?.previous()
                    }
                    DashButton {
                        width: 46
                        height: 34
                        filled: true
                        icon: page.playing ? "pause" : "play_arrow"
                        iconSize: 20
                        onClicked: page.player?.togglePlaying()
                    }
                    DashButton {
                        width: 34
                        height: 34
                        icon: "skip_next"
                        onClicked: page.player?.next()
                    }
                }
            }

            DashCard {
                width: parent.width
                padding: 14
                spacing: 12
                caption: "POWER"

                // Power profiles (laptop)
                Row {
                    id: profiles
                    visible: Host.laptop
                    width: parent.width
                    spacing: 5
                    readonly property var items: [
                        { label: "ECO", profile: PowerProfile.PowerSaver },
                        { label: "BAL", profile: PowerProfile.Balanced },
                        { label: "PERF", profile: PowerProfile.Performance },
                    ].filter(p => p.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

                    Repeater {
                        model: profiles.items
                        delegate: DashButton {
                            required property var modelData
                            width: (profiles.width - profiles.spacing * (profiles.items.length - 1)) / profiles.items.length
                            height: 28
                            text: modelData.label
                            filled: PowerProfiles.profile === modelData.profile
                            onClicked: PowerProfiles.profile = modelData.profile
                        }
                    }
                }

                Row {
                    id: powerRow
                    property var hovered: null  // button under the mouse, for the hint
                    width: parent.width
                    spacing: 5
                    readonly property real size: (width - spacing * 4) / 5

                    Repeater {
                        model: [
                            { icon: "lock", label: "Lock", confirm: false, cmd: ["loginctl", "lock-session"] },
                            { icon: "bedtime", label: "Suspend", confirm: false, cmd: ["systemctl", "suspend"] },
                            { icon: "logout", label: "Log out", confirm: true, cmd: ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"] },
                            { icon: "restart_alt", label: "Reboot", confirm: true, cmd: ["systemctl", "reboot"] },
                            { icon: "power_settings_new", label: "Shut down", confirm: true, cmd: ["systemctl", "poweroff"] },
                        ]
                        delegate: DashButton {
                            id: pb
                            required property var modelData
                            property bool armed: false
                            width: powerRow.size
                            height: powerRow.size
                            icon: modelData.icon
                            filled: armed

                            onContainsMouseChanged: {
                                if (containsMouse)
                                    powerRow.hovered = pb;
                                else if (powerRow.hovered === pb)
                                    powerRow.hovered = null;
                            }
                            onClicked: {
                                if (modelData.confirm && !armed) {
                                    armed = true;
                                    disarm.restart();
                                    return;
                                }
                                page.dashboard?.close();
                                Quickshell.execDetached(modelData.cmd);
                            }

                            Timer {
                                id: disarm
                                interval: 3000
                                onTriggered: pb.armed = false
                            }
                        }
                    }
                }

                // What the hovered button does
                Mono {
                    readonly property var hb: powerRow.hovered
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: !hb ? " " : hb.armed ? "CLICK AGAIN TO " + hb.modelData.label.toUpperCase() : hb.modelData.label.toUpperCase()
                    color: hb?.armed ? Theme.colors.text : Theme.colors.outline
                }
            }
        }
    }
}
