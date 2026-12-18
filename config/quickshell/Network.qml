import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

MouseArea {
    id: root
    readonly property var win: QsWindow.window

    // ── Bar icon: current connection ─────────────────────
    readonly property var device: Networking.devices.values.find(d => d.connected) ?? null
    readonly property bool onWifi: device?.type === DeviceType.Wifi
    readonly property var network: onWifi ? (device.networks.values.find(n => n.connected) ?? null) : null
    readonly property real strength: network?.signalStrength ?? 0

    function wifiIcon(s) {
        return s > 0.75 ? "signal_wifi_4_bar" : s > 0.5 ? "network_wifi_3_bar" : s > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: popup.toggle()

    StatusLabel {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        chip: true
        open: popup.shown
        hovered: root.containsMouse
        label: "NET"
        value: !root.device ? "OFF" : !root.onWifi ? "ETH" : "WIFI " + Math.round(root.strength * 100) + "%"
        valueColor: root.device ? Theme.colors.text : Theme.colors.error
    }

    // ── Wi-Fi, through nmcli ─────────────────────────────
    property bool hasWifi: false
    property bool wifiOn: false
    property var networks: []    // [{ ssid, signal, secure, active }]
    property var saved: []       // names of saved Wi-Fi connections
    property string expanded: "" // network whose password field is open
    property string connecting: ""
    property string error: ""

    // nmcli -t separates fields with ":" and escapes ":" inside values as "\:"
    function splitTerse(line) {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length)
                cur += line[++i];
            else if (c === ":") {
                out.push(cur);
                cur = "";
            } else
                cur += c;
        }
        out.push(cur);
        return out;
    }

    function refresh() {
        if (!radioProc.running)
            radioProc.running = true;
        if (!savedProc.running)
            savedProc.running = true;
        if (wifiOn && !listProc.running)
            listProc.running = true;
    }

    function run(cmd) {
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function connect(n, password) {
        error = "";
        connecting = n.ssid;
        if (saved.includes(n.ssid))
            run(["nmcli", "connection", "up", "id", n.ssid]);
        else if (!n.secure)
            run(["nmcli", "device", "wifi", "connect", n.ssid]);
        else
            run(["nmcli", "device", "wifi", "connect", n.ssid, "password", password]);
    }

    function forget(ssid) {
        run(["nmcli", "connection", "delete", "id", ssid]);
    }

    function setWifi(on) {
        wifiOn = on;
        if (!on)
            networks = [];
        run(["nmcli", "radio", "wifi", on ? "on" : "off"]);
    }

    // Does this machine have Wi-Fi at all?
    Process {
        running: true
        command: ["nmcli", "-t", "-f", "TYPE", "device"]
        stdout: StdioCollector {
            onStreamFinished: root.hasWifi = text.split("\n").includes("wifi")
        }
    }

    Process {
        id: radioProc
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: root.wifiOn = text.trim() === "enabled"
        }
    }

    Process {
        id: savedProc
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.saved = text.split("\n").filter(l => l !== "").map(root.splitTerse).filter(f => f[1] === "802-11-wireless").map(f => f[0])
        }
    }

    Process {
        id: listProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                // One entry per network name: the connected one, or else the strongest
                const best = {};
                for (const l of text.split("\n")) {
                    if (l === "")
                        continue;
                    const f = root.splitTerse(l);
                    const ssid = f[1];
                    if (!ssid)
                        continue;  // hidden networks
                    const n = {
                        ssid: ssid,
                        signal: Number(f[2]),
                        secure: f[3] !== "" && f[3] !== "--",
                        active: f[0] === "*"
                    };
                    const prev = best[ssid];
                    if (!prev || n.active || (!prev.active && n.signal > prev.signal))
                        best[ssid] = n;
                }
                root.networks = Object.values(best).sort((a, b) => (b.active - a.active) || (b.signal - a.signal)).slice(0, 12);
            }
        }
    }

    // Connecting, forgetting and switching Wi-Fi on/off
    Process {
        id: actionProc
        stderr: StdioCollector {
            id: actionErr
        }
        onExited: code => {
            if (code !== 0) {
                // nmcli's last line is the reason, e.g. "Secrets were required, but not provided"
                root.error = actionErr.text.trim().split("\n").pop() || "That didn't work";
            } else {
                root.error = "";
                root.expanded = "";
            }
            root.connecting = "";
            root.refresh();
        }
    }

    // IPv4 address of each connected wired device: { name: "192.168.1.24" }
    property var addresses: ({})
    Process {
        id: addrProc
        command: ["ip", "-4", "-o", "addr", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const l of text.split("\n")) {
                    const m = l.match(/^\d+:\s+(\S+)\s+inet\s+([\d.]+)/);
                    if (m && !out[m[1]])
                        out[m[1]] = m[2];
                }
                root.addresses = out;
            }
        }
    }

    // Four signal bars, lit up to the strength
    component SignalBars: Row {
        property real strength: 0  // 0..1
        property color litColor: Theme.colors.text
        spacing: 2
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: 3
                height: 5 + index * 3
                radius: 1
                color: parent.strength * 4 > index + 0.25 ? parent.litColor : Theme.colors.surfaceContainerHigh
            }
        }
    }

    // Refresh while the popup is open
    Timer {
        interval: 5000
        repeat: true
        running: popup.shown && root.hasWifi
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Connections {
        target: popup
        function onShownChanged() {
            if (popup.shown && !addrProc.running)
                addrProc.running = true;
        }
    }

    // ── Popup ────────────────────────────────────────────
    BarPopup {
        id: popup
        anchorItem: root
        barWindow: root.win
        contentWidth: 330

        // Wired connections: ETHERNET ...... CONNECTED · 192.168.1.24
        Repeater {
            model: Networking.devices.values.filter(d => d.name !== "lo" && d.type !== DeviceType.Wifi)
            delegate: Item {
                required property var modelData
                width: parent.width
                height: 20

                Mono {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "ETHERNET"
                }
                Text {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    text: modelData.connected ? "CONNECTED" + (root.addresses[modelData.name] ? " · " + root.addresses[modelData.name] : "") : "UNPLUGGED"
                    color: modelData.connected ? Theme.colors.text : Theme.colors.outline
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.tiny
                    font.letterSpacing: 1
                }
            }
        }

        // ── Wi-Fi section (machines with Wi-Fi only) ─────
        Column {
            visible: root.hasWifi
            width: parent.width
            spacing: 8

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.colors.outlineVariant
            }

            Item {
                width: parent.width
                height: 26

                Mono {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "WI-FI"
                }
                SettingSwitch {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    checked: root.wifiOn
                    onToggled: v => root.setWifi(v)
                }
            }

            Mono {
                visible: root.wifiOn && root.networks.length === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: 6
                bottomPadding: 6
                text: "LOOKING FOR NETWORKS…"
            }

            // Network list, scrolling when long
            Flickable {
                visible: root.wifiOn && root.networks.length > 0
                width: parent.width
                height: Math.min(listCol.implicitHeight, 300)
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: listCol
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: root.networks
                        delegate: Column {
                            id: net
                            required property var modelData
                            readonly property bool isSaved: root.saved.includes(modelData.ssid)
                            readonly property bool open: root.expanded === modelData.ssid
                            readonly property bool busy: root.connecting === modelData.ssid
                            width: listCol.width
                            spacing: 6

                            MouseArea {
                                id: netRow
                                width: parent.width
                                height: 38
                                hoverEnabled: true
                                cursorShape: net.modelData.active ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (net.modelData.active || net.busy)
                                        return;
                                    root.error = "";
                                    if (net.modelData.secure && !net.isSaved)
                                        root.expanded = net.open ? "" : net.modelData.ssid;
                                    else
                                        root.connect(net.modelData, "");
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 9
                                    color: Theme.colors.surfaceContainer
                                    opacity: net.modelData.active || net.open ? 1 : netRow.containsMouse ? 0.5 : 0
                                }

                                SignalBars {
                                    id: bars
                                    anchors {
                                        left: parent.left
                                        leftMargin: 12
                                        verticalCenter: parent.verticalCenter
                                    }
                                    strength: net.modelData.signal / 100
                                    litColor: net.modelData.active ? Theme.colors.primary : Theme.colors.text
                                }

                                Text {
                                    anchors {
                                        left: bars.right
                                        leftMargin: 14
                                        right: netStatus.left
                                        rightMargin: 8
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: net.modelData.ssid
                                    elide: Text.ElideRight
                                    color: net.modelData.active ? Theme.colors.text : Theme.colors.subtext
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize.body
                                    font.weight: net.modelData.active ? Font.Medium : Font.Normal
                                }

                                // CONNECTED / SAVED / LOCKED / OPEN; × to forget a saved one
                                Row {
                                    id: netStatus
                                    anchors {
                                        right: parent.right
                                        rightMargin: 12
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 6

                                    Mono {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: net.busy ? "…" : net.modelData.active ? "CONNECTED" : net.isSaved ? "SAVED" : net.modelData.secure ? "LOCKED" : "OPEN"
                                        color: net.modelData.active ? Theme.colors.primary : Theme.colors.outline
                                    }
                                    MouseArea {
                                        id: forgetBtn
                                        visible: net.isSaved && netRow.containsMouse
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 18
                                        height: 18
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.forget(net.modelData.ssid)

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            font.pixelSize: 15
                                            color: forgetBtn.containsMouse ? Theme.colors.error : Theme.colors.outline
                                        }
                                    }
                                }
                            }

                            // Password for a new secured network
                            Row {
                                visible: net.open
                                width: parent.width
                                spacing: 6

                                Rectangle {
                                    width: parent.width - connectBtn.width - 6
                                    height: 32
                                    radius: 9
                                    color: "transparent"
                                    border.width: 1
                                    border.color: pass.activeFocus ? Qt.alpha(Theme.colors.primary, 0.6) : Theme.colors.outlineVariant

                                    TextInput {
                                        id: pass
                                        anchors {
                                            fill: parent
                                            leftMargin: 12
                                            rightMargin: 12
                                        }
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        color: Theme.colors.text
                                        font.family: Theme.monoFont
                                        font.pixelSize: Theme.fontSize.body
                                        clip: true
                                        onVisibleChanged: if (visible) {
                                            text = "";
                                            forceActiveFocus();
                                        }
                                        onAccepted: root.connect(net.modelData, text)

                                        Mono {
                                            visible: pass.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "PASSWORD"
                                        }
                                    }
                                }

                                DashButton {
                                    id: connectBtn
                                    height: 32
                                    padding: 12
                                    filled: true
                                    text: net.busy ? "…" : "Join"
                                    onClicked: root.connect(net.modelData, pass.text)
                                }
                            }
                        }
                    }
                }
            }

            // What went wrong, if anything
            Text {
                visible: root.error !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: root.error
                color: Theme.colors.error
                font.family: Theme.font
                font.pixelSize: Theme.fontSize.small
            }
        }

        Row {
            width: parent.width
            spacing: 8

            DashButton {
                width: (parent.width - parent.spacing) / 2
                height: 34
                text: "nmtui"
                onClicked: {
                    popup.close();
                    Apps.runInTerminal(["nmtui"]);
                }
            }
            DashButton {
                width: (parent.width - parent.spacing) / 2
                height: 34
                text: "Settings"
                onClicked: {
                    popup.close();
                    Quickshell.execDetached(["nm-connection-editor"]);
                }
            }
        }
    }
}
