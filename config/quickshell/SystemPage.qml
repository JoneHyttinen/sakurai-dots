import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// System tab: CPU / memory / GPU cards with history graphs, network and
// disks on the left, the busiest processes on the right.
Item {
    id: page
    property bool active: false  // true while this tab is showing

    // ── Data that's only collected while the tab is open ──
    property string kernel: ""
    property string cpuName: ""   // "RYZEN 7 5800X"
    property int threads: 1
    property var gpu: null        // { util, used, total, temp } or null
    property var gpuHistory: []
    property bool gpuChecked: false
    property var disks: []        // [{ target, size, used }]
    property var procs: []        // [{ pid, cpu, mem, name }]

    readonly property var netDevice: Networking.devices.values.find(d => d.connected) ?? null
    readonly property string netKind: !netDevice ? "OFFLINE" : netDevice.type === DeviceType.Wifi ? "WIFI" : "ETH"

    function fmtUptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return ((d > 0 ? d + "D " : "") + (h > 0 || d > 0 ? h + "H " : "") + m + "M");
    }
    // "412 / 931 GB", or TB once it's that big
    function size(used, total) {
        const tb = total >= 1e12;
        const unit = tb ? 1e12 : 1e9;
        const f = v => tb ? (v / unit).toFixed(1) : Math.round(v / unit);
        return f(used) + " / " + f(total) + (tb ? " TB" : " GB");
    }
    // Bytes per second → { value, unit } in bits
    function rate(bytesPerSec) {
        const bits = bytesPerSec * 8;
        if (bits >= 1e9)
            return { value: (bits / 1e9).toFixed(2), unit: "GBIT/S" };
        if (bits >= 1e6)
            return { value: (bits / 1e6).toFixed(1), unit: "MBIT/S" };
        return { value: (bits / 1e3).toFixed(0), unit: "KBIT/S" };
    }

    // Right of the tab bar: kernel and uptime
    property Component headerRight: Component {
        Mono {
            text: "LINUX " + page.kernel.toUpperCase() + " · UP " + page.fmtUptime(SystemStats.uptime)
        }
    }

    implicitHeight: col.implicitHeight

    Process {
        running: true
        command: ["uname", "-r"]
        stdout: StdioCollector {
            onStreamFinished: page.kernel = text.trim()
        }
    }

    // CPU model, shortened: "AMD Ryzen 7 5800X 8-Core Processor" → "RYZEN 7 5800X"
    FileView {
        path: "/proc/cpuinfo"
        onLoaded: {
            const t = text();
            page.threads = Math.max(1, (t.match(/^processor\s*:/gm) ?? []).length);
            const name = t.match(/^model name\s*:\s*(.*)$/m)?.[1] ?? "";
            page.cpuName = name.replace(/\(R\)|\(TM\)/g, "").replace(/^(AMD|Intel)\s+/, "").replace(/^\d+th Gen\s+/i, "").replace(/^Intel\s+/, "").replace(/^Core\s+/, "").replace(/\s*(\d+-Core\s+)?Processor.*$/, "").replace(/\s+CPU\s*@.*$/, "").replace(/\s+with .*$/, "").trim().toUpperCase();
        }
    }

    // GPU: NVIDIA through nvidia-smi, AMD through the kernel's sysfs readings.
    // Prints "usage%, usedMiB, totalMiB, temp°C".
    Process {
        id: gpuProc
        command: ["sh", "-c", 'if command -v nvidia-smi >/dev/null 2>&1; then ' + '  nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits | head -n1; ' + 'else for d in /sys/class/drm/card*/device; do ' + '  if [ -f "$d/gpu_busy_percent" ]; then ' + '    echo "$(cat "$d/gpu_busy_percent"), $(( $(cat "$d/mem_info_vram_used") / 1048576 )), ' + '$(( $(cat "$d/mem_info_vram_total") / 1048576 )), $(( $(cat "$d"/hwmon/hwmon*/temp1_input) / 1000 ))"; break; ' + '  fi; done; fi']
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",").map(s => Number(s.trim()));
                page.gpu = f.length === 4 && f.every(isFinite) ? {
                    util: f[0],
                    used: f[1],
                    total: f[2],
                    temp: f[3]
                } : null;
                if (page.gpu)
                    page.gpuHistory = SystemStats.push(page.gpuHistory, page.gpu.util / 100);
                page.gpuChecked = true;
            }
        }
    }

    // Real filesystems only
    Process {
        id: diskProc
        command: ["df", "-B1", "--output=source,target,size,used", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay", "-x", "squashfs"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Shortest mount point per device: "/" rather than "/var/tmp"
                const byDev = {};
                for (const f of text.trim().split("\n").slice(1).map(l => l.trim().split(/\s+/))) {
                    if (f.length !== 4 || f[1].startsWith("/boot") || f[1] === "/efi")
                        continue;
                    if (!byDev[f[0]] || f[1].length < byDev[f[0]].target.length)
                        byDev[f[0]] = { target: f[1], size: Number(f[2]), used: Number(f[3]) };
                }
                page.disks = Object.values(byDev).sort((a, b) => a.target.localeCompare(b.target)).slice(0, 4);
            }
        }
    }

    // top's second sample shows current usage (its first one averages since boot).
    // LC_ALL=C keeps decimals as "1.5" instead of "1,5".
    Process {
        id: procProc
        command: ["sh", "-c", "LC_ALL=C top -b -n 2 -d 1 -o %CPU -w 512 | " + "awk '/^ *PID/ { f++; next } f == 2 && NF >= 12 { print $1 \"\\t\" $9 \"\\t\" $10 \"\\t\" $12 }' | head -n 7"]
        stdout: StdioCollector {
            onStreamFinished: {
                page.procs = text.trim().split("\n").filter(l => l !== "").map(l => {
                    const f = l.split("\t");
                    // top counts one full core as 100%; show a share of the whole CPU
                    return {
                        pid: f[0],
                        cpu: Number(f[1]) / page.threads,
                        mem: Number(f[2]),
                        name: f[3]
                    };
                });
            }
        }
    }

    function refresh(fast) {
        if (!gpuProc.running)
            gpuProc.running = true;
        if (!procProc.running)
            procProc.running = true;
        if (!fast && !diskProc.running)
            diskProc.running = true;
    }
    onActiveChanged: if (active)
        refresh(false)

    Timer {
        interval: 2000
        repeat: true
        running: page.active
        onTriggered: page.refresh(true)
    }
    Timer {
        interval: 30000  // disk usage changes slowly
        repeat: true
        running: page.active
        onTriggered: if (!diskProc.running)
            diskProc.running = true
    }

    // Big mono number with a note beside it: "14%  RYZEN · 16T"
    component BigStat: Row {
        property string value
        property string note
        width: parent?.width ?? 0
        spacing: 12

        Text {
            id: bigText
            text: parent.value
            color: Theme.colors.text
            font.family: Theme.monoFont
            font.pixelSize: Math.round(30 * Theme.fontScale)
            font.weight: Font.Bold
        }
        Text {
            anchors.baseline: bigText.baseline
            width: parent.width - bigText.width - parent.spacing
            elide: Text.ElideRight
            text: parent.note
            color: Theme.colors.subtext
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.small
            font.letterSpacing: 1
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: 16

        // ── CPU, memory, GPU ─────────────────────────────
        Row {
            id: topRow
            width: parent.width
            spacing: 14
            readonly property real cardWidth: (width - spacing * 2) / 3

            DashCard {
                width: topRow.cardWidth
                caption: "CPU"
                trailing: isFinite(SystemStats.cpuTemp) ? Math.round(SystemStats.cpuTemp) + " °C" : ""
                spacing: 14

                BigStat {
                    value: Math.round(SystemStats.cpuPercent * 100) + "%"
                    note: (page.cpuName !== "" ? page.cpuName + " · " : "") + page.threads + "T"
                }
                HistoryGraph {
                    width: parent.width
                    height: 46
                    values: SystemStats.cpuHistory
                }
            }

            DashCard {
                width: topRow.cardWidth
                caption: "MEMORY"
                spacing: 14

                BigStat {
                    value: Math.round(SystemStats.memPercent * 100) + "%"
                    note: SystemStats.gib(SystemStats.memUsed) + " / " + SystemStats.gib(SystemStats.memTotal) + " GB"
                }
                HistoryGraph {
                    width: parent.width
                    height: 46
                    values: SystemStats.memHistory
                }
            }

            DashCard {
                width: topRow.cardWidth
                caption: "GPU"
                trailing: page.gpu ? Math.round(page.gpu.temp) + " °C" : ""
                spacing: 14

                BigStat {
                    value: page.gpu ? page.gpu.util + "%" : "—"
                    note: page.gpu ? "VRAM " + (page.gpu.used / 1024).toFixed(1) + " / " + Math.round(page.gpu.total / 1024) + " GB" : page.gpuChecked ? "NO READINGS" : "READING…"
                }
                HistoryGraph {
                    width: parent.width
                    height: 46
                    values: page.gpuHistory
                }
            }
        }

        // ── Network + disks | processes ──────────────────
        Row {
            id: bottomRow
            width: parent.width
            spacing: 14
            readonly property real sideWidth: Math.round(width * 0.315)

            Column {
                id: sideCol
                width: bottomRow.sideWidth
                spacing: 14

                DashCard {
                    width: parent.width
                    caption: "NETWORK · " + page.netKind
                    spacing: 10

                    Repeater {
                        model: [
                            { icon: "arrow_downward", label: "DOWN", value: SystemStats.netDown },
                            { icon: "arrow_upward", label: "UP", value: SystemStats.netUp },
                        ]
                        delegate: Item {
                            required property var modelData
                            readonly property var r: page.rate(modelData.value)
                            width: parent.width
                            height: 28

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: modelData.icon
                                    font.pixelSize: 15
                                    color: Theme.colors.subtext
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: Theme.colors.subtext
                                    font.family: Theme.monoFont
                                    font.pixelSize: Theme.fontSize.small
                                    font.letterSpacing: 1
                                }
                            }
                            Row {
                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 8
                                Text {
                                    id: rateText
                                    text: r.value
                                    color: Theme.colors.text
                                    font.family: Theme.monoFont
                                    font.pixelSize: Math.round(18 * Theme.fontScale)
                                    font.weight: Font.Bold
                                }
                                Mono {
                                    anchors.baseline: rateText.baseline
                                    text: r.unit
                                    font.letterSpacing: 1
                                }
                            }
                        }
                    }
                }

                DashCard {
                    width: parent.width
                    caption: "DISKS"
                    spacing: 12

                    Repeater {
                        model: page.disks
                        delegate: Column {
                            id: disk
                            required property var modelData
                            readonly property real frac: modelData.size > 0 ? modelData.used / modelData.size : 0
                            readonly property int segments: 24
                            width: parent.width
                            spacing: 8

                            Item {
                                width: parent.width
                                height: 18
                                Text {
                                    anchors.left: parent.left
                                    width: parent.width - usage.width - 8
                                    text: disk.modelData.target
                                    elide: Text.ElideMiddle
                                    color: Theme.colors.text
                                    font.family: Theme.monoFont
                                    font.pixelSize: Theme.fontSize.small
                                }
                                Text {
                                    id: usage
                                    anchors.right: parent.right
                                    text: page.size(disk.modelData.used, disk.modelData.size)
                                    color: Theme.colors.subtext
                                    font.family: Theme.monoFont
                                    font.pixelSize: Theme.fontSize.small
                                }
                            }
                            // Segmented bar; turns red when nearly full
                            Row {
                                spacing: 3
                                Repeater {
                                    model: disk.segments
                                    delegate: Rectangle {
                                        required property int index
                                        width: (disk.width - 3 * (disk.segments - 1)) / disk.segments
                                        height: 8
                                        radius: 2
                                        color: index < Math.round(disk.frac * disk.segments) ? (disk.frac > 0.85 ? Theme.colors.error : Theme.colors.primary) : Theme.colors.surfaceContainerHigh
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Processes using the most CPU
            DashCard {
                width: bottomRow.width - bottomRow.sideWidth - bottomRow.spacing
                height: Math.max(implicitHeight, sideCol.implicitHeight)
                padding: 16
                spacing: 4

                // Column heads
                Item {
                    width: parent.width
                    height: 24
                    Mono {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: "PID"
                    }
                    Mono {
                        x: 70
                        anchors.verticalCenter: parent.verticalCenter
                        text: "PROCESS"
                    }
                    Mono {
                        x: parent.width - 230
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CPU"
                    }
                    Mono {
                        anchors {
                            right: parent.right
                            rightMargin: 10
                            verticalCenter: parent.verticalCenter
                        }
                        text: "MEM"
                    }
                }

                Repeater {
                    model: page.procs
                    delegate: MouseArea {
                        id: proc
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: 32
                        hoverEnabled: true

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: Theme.colors.surfaceContainer
                            opacity: proc.containsMouse ? 1 : 0
                        }

                        Text {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: proc.modelData.pid
                            color: Theme.colors.outline
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSize.small
                        }
                        Text {
                            x: 70
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70 - 240
                            text: proc.modelData.name
                            elide: Text.ElideRight
                            color: Theme.colors.text
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSize.body
                        }
                        // CPU bar, scaled so the busiest row fills it
                        Rectangle {
                            x: parent.width - 230
                            anchors.verticalCenter: parent.verticalCenter
                            width: 90
                            height: 4
                            radius: 2
                            color: Theme.colors.surfaceContainerHigh

                            Rectangle {
                                width: parent.width * Math.min(1, proc.modelData.cpu / Math.max(1, page.procs[0]?.cpu ?? 1) * 0.75)
                                height: parent.height
                                radius: 2
                                color: Theme.colors.primary
                            }
                        }
                        Text {
                            x: parent.width - 128
                            anchors.verticalCenter: parent.verticalCenter
                            text: proc.modelData.cpu.toFixed(1) + "%"
                            color: Theme.colors.text
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSize.small
                        }
                        Text {
                            anchors {
                                right: parent.right
                                rightMargin: 10
                                verticalCenter: parent.verticalCenter
                            }
                            text: proc.modelData.mem.toFixed(1) + "%"
                            color: Theme.colors.subtext
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSize.small
                        }
                    }
                }

                Mono {
                    visible: page.procs.length === 0
                    leftPadding: 10
                    text: "READING…"
                }
            }
        }
    }
}
