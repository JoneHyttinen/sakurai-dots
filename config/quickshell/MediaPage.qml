import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Widgets
import Quickshell.Services.Pipewire

// Media tab: the player card (big cover, serif title, progress, controls,
// volume) and the cava spectrum under it. Players are picked in the header.
Item {
    id: page
    property bool active: false  // true while this tab is showing; runs the visualizer
    property var dashboard: null  // closed when jumping to the player

    // The player picked in the header, or else the one that's playing
    property var chosen: null
    readonly property var players: Mpris.players.values
    readonly property var player: (chosen !== null && players.includes(chosen)) ? chosen : players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false

    // Visualizer levels from cava, 0..1
    property var levels: []

    // Volume: the player's own where supported, otherwise the system volume
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool playerVolume: player?.volumeSupported ?? false
    readonly property real vol: playerVolume ? player.volume : (sink?.audio?.volume ?? 0)

    function setVol(v) {
        v = Math.max(0, Math.min(1, v));
        if (playerVolume)
            player.volume = v;
        else if (sink?.audio)
            sink.audio.volume = v;
    }

    // Spotify reports cover art at an address that doesn't serve the image
    function artUrl(url) {
        if (!url)
            return "";
        return url.replace("https://open.spotify.com/image/", "https://i.scdn.co/image/");
    }
    function fmt(s) {
        if (!isFinite(s) || s < 0)
            s = 0;
        const h = Math.floor(s / 3600);
        const m = Math.floor(s % 3600 / 60);
        const sec = Math.floor(s % 60);
        const pad = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : m + ":" + pad(sec);
    }

    // "GOTHIC SUMMER · 2024"
    readonly property string albumLine: {
        const year = String(player?.metadata?.["xesam:contentCreated"] ?? "").slice(0, 4);
        return [player?.trackAlbum, /^\d{4}$/.test(year) ? year : ""].filter(s => s).join(" · ").toUpperCase();
    }

    // Right of the tab bar: one chip per player
    property Component headerRight: Component {
        Row {
            spacing: 8

            Repeater {
                model: page.players
                delegate: DashButton {
                    required property var modelData
                    height: 32
                    text: modelData.identity
                    filled: modelData === page.player
                    onClicked: page.chosen = modelData
                }
            }
        }
    }

    implicitHeight: col.implicitHeight

    PwObjectTracker {
        objects: [page.sink]
    }

    // Players don't report their position continuously, so ask once a second
    Timer {
        interval: 1000
        repeat: true
        running: page.active && page.playing
        onTriggered: page.player?.positionChanged()
    }

    Process {
        running: page.active && page.playing && Config.performance.visualizer
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/quickshell/cava.conf"]
        stdout: SplitParser {
            onRead: data => page.levels = data.split(";").filter(s => s !== "").map(n => Number(n) / 100)
        }
        onRunningChanged: if (!running)
            page.levels = []
    }

    Column {
        id: col
        width: parent.width
        spacing: 16

        // ── Nothing playing ──────────────────────────────
        DashCard {
            visible: page.player === null
            width: parent.width

            Item {
                width: parent.width
                height: 160

                Mono {
                    anchors.centerIn: parent
                    text: "◆ NOTHING PLAYING"
                }
            }
        }

        // ── Player ───────────────────────────────────────
        ClippingRectangle {
            visible: page.player !== null
            width: parent.width
            height: 260
            radius: Theme.radius + 2
            color: "transparent"

            // Blurred album art behind everything, very faint
            Image {
                id: bgArt
                anchors.fill: parent
                source: Config.performance.mediaBlur ? page.artUrl(page.player?.trackArtUrl) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: bgArt
                visible: bgArt.status === Image.Ready && Config.performance.mediaBlur
                blurEnabled: true
                blur: 1.0
                blurMax: 64
                saturation: 0.1
                opacity: 0.18
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.radius + 2
                color: "transparent"
                border.width: 1
                border.color: Theme.colors.outlineVariant
            }

            // Cover
            ClippingRectangle {
                id: art
                anchors {
                    left: parent.left
                    top: parent.top
                    margins: 20
                }
                width: 220
                height: 220
                radius: 14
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
                    font.pixelSize: 56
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

            // Track info
            Column {
                id: info
                anchors {
                    left: art.right
                    leftMargin: 26
                    right: parent.right
                    rightMargin: 20
                    top: art.top
                    topMargin: 6
                }
                spacing: 4

                Row {
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7
                        height: 7
                        rotation: 45
                        antialiasing: true
                        color: page.playing ? Theme.colors.primary : Theme.colors.outline
                    }
                    Mono {
                        anchors.verticalCenter: parent.verticalCenter
                        text: page.playing ? "NOW PLAYING" : "PAUSED"
                    }
                }
                Text {
                    width: parent.width
                    text: page.player?.trackTitle || "Unknown title"
                    elide: Text.ElideRight
                    color: Theme.colors.text
                    font.family: Theme.serifFont
                    font.pixelSize: Math.round(40 * Theme.fontScale)
                    font.weight: Font.Medium
                }
                Text {
                    width: parent.width
                    text: page.player?.trackArtist || page.player?.identity || ""
                    elide: Text.ElideRight
                    color: Theme.colors.subtext
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize.large
                }
                Mono {
                    visible: text !== ""
                    width: parent.width
                    topPadding: 4
                    elide: Text.ElideRight
                    text: page.albumLine
                }
            }

            // Progress; drag to seek
            Item {
                id: progress
                anchors {
                    left: info.left
                    right: info.right
                    bottom: controls.top
                    bottomMargin: 18
                }
                height: 20

                Text {
                    id: posText
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.fmt(page.player?.position ?? 0)
                    color: Theme.colors.subtext
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.small
                }
                SliderBar {
                    anchors {
                        left: posText.right
                        leftMargin: 14
                        right: lenText.left
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    live: false
                    value: (page.player?.length ?? 0) > 0 ? page.player.position / page.player.length : 0
                    onMoved: v => {
                        if (!page.player?.canSeek)
                            return;
                        page.player.position = v * page.player.length;
                        page.player.positionChanged();
                    }
                }
                Text {
                    id: lenText
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    text: page.fmt(page.player?.length ?? 0)
                    color: Theme.colors.subtext
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.small
                }
            }

            // Controls
            Row {
                id: controls
                anchors {
                    left: info.left
                    bottom: art.bottom
                    bottomMargin: 8
                }
                spacing: 8

                DashButton {
                    visible: page.player?.shuffleSupported ?? false
                    width: 42
                    height: 42
                    icon: "shuffle"
                    lit: page.player?.shuffle ?? false
                    onClicked: page.player.shuffle = !page.player.shuffle
                }
                DashButton {
                    width: 42
                    height: 42
                    icon: "skip_previous"
                    onClicked: page.player?.previous()
                }
                DashButton {
                    width: 60
                    height: 42
                    filled: true
                    icon: page.playing ? "pause" : "play_arrow"
                    iconSize: 22
                    onClicked: page.player?.togglePlaying()
                }
                DashButton {
                    width: 42
                    height: 42
                    icon: "skip_next"
                    onClicked: page.player?.next()
                }
                DashButton {
                    visible: page.player?.loopSupported ?? false
                    readonly property int loop: page.player?.loopState ?? MprisLoopState.None
                    width: 42
                    height: 42
                    icon: loop === MprisLoopState.Track ? "repeat_one" : "repeat"
                    lit: loop !== MprisLoopState.None
                    // Off → whole playlist → one track → off
                    onClicked: page.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                }
            }

            // Volume; scroll anywhere on it too
            Item {
                anchors {
                    right: info.right
                    verticalCenter: controls.verticalCenter
                }
                width: 280
                height: 26

                LevelRow {
                    anchors.fill: parent
                    label: "VOL"
                    mutable: false
                    value: page.vol
                    onMoved: v => page.setVol(v)
                }
                WheelHandler {
                    onWheel: event => page.setVol(page.vol + (event.angleDelta.y > 0 ? 0.05 : -0.05))
                }
            }
        }

        // ── Spectrum ─────────────────────────────────────
        DashCard {
            visible: page.player !== null && Config.performance.visualizer
            width: parent.width
            caption: "SPECTRUM"
            trailing: page.levels.length > 0 ? "CAVA · " + page.levels.length + " BARS" : page.playing ? "CAVA" : "PAUSED"
            spacing: 14

            Waveform {
                width: parent.width
                height: 64
                mirrored: true
                count: page.levels.length > 0 ? page.levels.length : 48
                barWidth: Math.max(4, (width - (count - 1) * 4) / count)
                color: Qt.alpha(Theme.colors.primary, 0.85)
                levels: page.levels
                seed: (page.player?.trackTitle ?? "") + (page.player?.trackArtist ?? "")
            }
        }
    }
}
