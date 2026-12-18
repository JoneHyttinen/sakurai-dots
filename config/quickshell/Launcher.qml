import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-launcher"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string query: ""
    property int selected: 0

    // ── Launch counts, saved between sessions ───────────────

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/quickshell/launcher-usage.json"
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: usage
            property var counts: ({})  // desktop entry id -> number of launches
        }
    }

    function uses(app) {
        return usage.counts[app.id] ?? 0;
    }

    function recordLaunch(app) {
        // Assign a new object so the change is noticed and saved
        const c = Object.assign({}, usage.counts);
        c[app.id] = (c[app.id] ?? 0) + 1;
        usage.counts = c;
    }

    // ── Apps and ranking ────────────────────────────────────

    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name))

    // Most used first, then alphabetical
    readonly property var appsByUsage: apps.slice().sort((a, b) => uses(b) - uses(a))

    // Name match quality, plus a small bonus for apps you launch often
    function score(app, q) {
        const name = app.name.toLowerCase();
        let s = 0;
        if (name === q)
            s = 100;
        else if (name.startsWith(q))
            s = 80;
        else if (name.split(/\s+/).some(w => w.startsWith(q)))
            s = 60;
        else if (name.includes(q))
            s = 40;
        else {
            const extra = [app.genericName, app.comment, String(app.keywords ?? "")].join(" ").toLowerCase();
            s = extra.includes(q) ? 20 : 0;
        }
        return s > 0 ? s + Math.min(15, uses(app)) : 0;
    }

    // ── Calculator ──────────────────────────────────────────

    // Returns a number for simple math like "2+2" or "2^10", otherwise null
    function calculate(text) {
        if (!/^[\d\s+\-*/().,%^]+$/.test(text))
            return null;  // only digits and operators
        if (!/\d/.test(text) || !/[+\-*/%^]/.test(text))
            return null;
        try {
            const expr = text.replace(/,/g, ".").replace(/\^/g, "**");
            const value = Function("return (" + expr + ")")();
            return Number.isFinite(value) ? Number(value.toPrecision(12)) : null;
        } catch (e) {
            return null;
        }
    }

    // ── File search ─────────────────────────────────────────
    // Type "/" followed by a name to search files and folders under $HOME.
    // Uses fd when installed (fast, skips hidden and gitignored files),
    // otherwise falls back to find.

    readonly property string searchRoot: Quickshell.env("HOME")
    readonly property bool fileMode: query.trim().startsWith("/")
    readonly property string fileQuery: fileMode ? query.trim().slice(1).trim() : ""

    property var fileResults: []   // [{kind: "file" | "dir", name, path}]
    property bool busy: false      // true from typing until results arrive
    property var buf: []           // lines collected from the running search
    property string runQuery: ""   // the query the running search was started with
    property bool rerun: false     // a newer query arrived while a search was running

    // Prints "d<TAB>path" for folders and "f<TAB>path" for files. Arguments are
    // passed positionally ($1 = query, $2 = root) so nothing is ever shell-parsed.
    readonly property string findScript: `
        if command -v fd >/dev/null 2>&1; then
            { fd -t d -F -i -a --max-results 150 -- "$1" "$2" | sed 's|/$||; s|^|d\t|'
              fd -t f -F -i -a --max-results 250 -- "$1" "$2" | sed 's|^|f\t|'
            } 2>/dev/null
        else
            find "$2" -name '.*' -prune -o -iname "*$1*" -printf '%y\t%p\n' 2>/dev/null | head -n 400
        fi
    `

    function basename(path) {
        return path.slice(path.lastIndexOf("/") + 1);
    }

    function pretty(path) {
        const home = Quickshell.env("HOME");
        return path.startsWith(home) ? "~" + path.slice(home.length) : path;
    }

    // Name match quality, with a small penalty for deeply nested paths
    function fileScore(path, q) {
        const name = basename(path).toLowerCase();
        let s = 0;
        if (name === q)
            s = 100;
        else if (name.startsWith(q))
            s = 80;
        else if (name.split(/[\s._-]+/).some(w => w.startsWith(q)))
            s = 60;
        else
            s = 40;
        return s - Math.min(path.split("/").length, 20) * 0.5;
    }

    function commitResults() {
        const q = runQuery.toLowerCase();
        const items = buf.map(line => {
            const i = line.indexOf("\t");
            const path = line.slice(i + 1);
            return {
                kind: line.slice(0, i) === "d" ? "dir" : "file",
                name: basename(path),
                path: path,
                s: fileScore(path, q)
            };
        });
        items.sort((a, b) => b.s - a.s);
        fileResults = items.slice(0, 60);
        busy = false;
        selected = 0;
    }

    function beginSearch() {
        buf = [];
        runQuery = fileQuery;
        finder.command = ["sh", "-c", findScript, "sh", runQuery, searchRoot];
        finder.running = true;
    }

    function startSearch() {
        if (fileQuery === "")
            return;
        if (finder.running) {
            // Stop the old search; onExited starts the new one
            rerun = true;
            finder.running = false;
        } else {
            beginSearch();
        }
    }

    onQueryChanged: {
        if (fileQuery !== "") {
            busy = true;
            debounce.restart();
        } else {
            debounce.stop();
            fileResults = [];
            busy = false;
        }
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: root.startSearch()
    }

    Process {
        id: finder
        stdout: SplitParser {
            onRead: line => {
                if (line !== "")
                    root.buf.push(line);
            }
        }
        onExited: {
            if (root.rerun) {
                root.rerun = false;
                root.beginSearch();
            } else {
                root.commitResults();
            }
        }
    }

    // ── Results: a mix of calculator, command, file and app rows ──

    readonly property var results: {
        const raw = query.trim();

        if (raw.startsWith("/"))
            return fileResults;

        if (raw.startsWith(">")) {
            const cmd = raw.slice(1).trim();
            return cmd !== "" ? [
                {
                    kind: "cmd",
                    cmd: cmd
                }
            ] : [];
        }

        const out = [];
        const value = calculate(raw);
        if (value !== null)
            out.push({
                kind: "calc",
                value: value
            });

        const q = raw.toLowerCase();
        const matched = q === "" ? appsByUsage : apps.map(a => ({
                    app: a,
                    s: score(a, q)
                })).filter(r => r.s > 0).sort((x, y) => y.s - x.s).map(r => r.app);

        return out.concat(matched.map(a => ({
                    kind: "app",
                    app: a
                })));
    }

    function launch(r, inTerminal) {
        if (!r)
            return;
        // Don't open a stale result while a newer search is still running
        if ((r.kind === "file" || r.kind === "dir") && busy)
            return;
        close();
        if (r.kind === "app") {
            recordLaunch(r.app);
            r.app.execute();
        } else if (r.kind === "file" || r.kind === "dir") {
            // xdg-open uses the default app for files, and the default
            // file explorer for directories
            Quickshell.execDetached(["xdg-open", r.path]);
        } else if (r.kind === "calc") {
            Quickshell.execDetached(["wl-copy", String(r.value)]);
        } else if (r.kind === "cmd") {
            if (inTerminal)
                Apps.runInTerminal(["sh", "-c", r.cmd + "; exec $SHELL"]);
            else
                Apps.runInTerminal(["sh", "-c", r.cmd + "; exec $SHELL"]);
        }
    }

    // Show a file in the default file explorer, selected inside its folder.
    // Uses the FileManager1 D-Bus interface (Nautilus, Dolphin, Thunar, Nemo...)
    // and falls back to just opening the parent folder.
    function reveal(r) {
        if (!r || r.kind !== "file")
            return;
        close();
        const uri = "file://" + r.path.split("/").map(encodeURIComponent).join("/");
        Quickshell.execDetached(["sh", "-c", `dbus-send --session --print-reply --dest=org.freedesktop.FileManager1 /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems array:string:"$1" string:"" >/dev/null 2>&1 || xdg-open "$(dirname "$2")"`, "sh", uri, r.path]);
    }

    // ── Opening and closing ─────────────────────────────────

    function open(target, initialText) {
        const mon = Hyprland.focusedMonitor;
        screen = target ?? Quickshell.screens.find(s => s.name === mon?.name) ?? Quickshell.screens[0];
        search.text = initialText ?? "";
        search.cursorPosition = search.text.length;
        selected = 0;
        visible = true;
        search.forceActiveFocus();
        openAnim.restart();
    }
    function close() {
        visible = false;
    }
    function toggle(target) {
        visible ? close() : open(target);
    }

    // Lets Hyprland open it: qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void {
            root.toggle();
        }
        // qs ipc call launcher files  ->  opens straight into file search
        function files(): void {
            root.open(null, "/");
        }
    }

    // Dimmed backdrop; clicking it closes the launcher
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.25
    }
    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Rectangle {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.22
        width: 560
        height: col.implicitHeight + 24
        radius: Theme.radius + 6
        color: Qt.alpha(Theme.colors.surface, Math.max(0.94, Config.appearance.panelOpacity))
        border.width: 1
        border.color: Theme.colors.outlineVariant

        ParallelAnimation {
            id: openAnim
            NumberAnimation {
                target: box
                property: "opacity"
                from: 0
                to: 1
                duration: 160
            }
            NumberAnimation {
                target: box
                property: "scale"
                from: 0.97
                to: 1
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        // Swallow clicks so they don't reach the backdrop
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: col
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 12
            }
            spacing: 8

            // Search field
            Rectangle {
                width: parent.width
                height: 44
                radius: 11
                color: Theme.colors.surfaceContainer
                border.width: 1
                border.color: search.activeFocus ? Qt.alpha(Theme.colors.primary, 0.6) : Theme.colors.outlineVariant

                Icon {
                    id: searchIcon
                    anchors {
                        left: parent.left
                        leftMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    name: root.query.trim().startsWith(">") ? "terminal" : root.fileMode ? "folder_open" : "search"
                    color: Theme.colors.subtext
                }

                TextInput {
                    id: search
                    anchors {
                        left: searchIcon.right
                        leftMargin: 10
                        right: parent.right
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    color: Theme.colors.text
                    selectionColor: Theme.colors.primary
                    selectedTextColor: Theme.colors.primaryText
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize.large
                    clip: true

                    onTextChanged: {
                        root.query = text;
                        root.selected = 0;
                        list.positionViewAtBeginning();
                    }

                    Keys.onPressed: event => {
                        const last = root.results.length - 1;
                        if (event.key === Qt.Key_Escape) {
                            root.close();
                        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                            root.selected = Math.min(root.selected + 1, last);
                        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                            root.selected = Math.max(root.selected - 1, 0);
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (event.modifiers & Qt.ControlModifier)
                                root.reveal(root.results[root.selected]);
                            else
                                root.launch(root.results[root.selected], event.modifiers & Qt.ShiftModifier);
                        } else {
                            return;
                        }
                        event.accepted = true;
                    }

                    Text {
                        visible: search.text === ""
                        text: "Search apps  ·  2+2  ·  > command  ·  / files"
                        color: Theme.colors.outline
                        font: search.font
                    }
                }
            }

            // Results
            ListView {
                id: list
                width: parent.width
                height: Math.min(count, 8) * 48
                visible: count > 0
                clip: true
                model: root.results
                currentIndex: root.selected
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 100
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                highlight: Rectangle {
                    radius: 10
                    color: Theme.colors.surfaceContainer
                    border.width: 1
                    border.color: Theme.colors.outlineVariant

                    Rectangle {
                        anchors {
                            left: parent.left
                            leftMargin: 1
                            verticalCenter: parent.verticalCenter
                        }
                        width: 2
                        height: parent.height - 20
                        radius: 1
                        color: Theme.colors.primary
                    }
                }

                delegate: MouseArea {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    readonly property bool isApp: modelData.kind === "app"
                    readonly property bool isFile: modelData.kind === "file" || modelData.kind === "dir"
                    // The "show in folder" button is only for files, never directories
                    readonly property bool canReveal: modelData.kind === "file"

                    readonly property string title: isApp ? modelData.app.name : isFile ? modelData.name : modelData.kind === "calc" ? "= " + modelData.value : modelData.cmd
                    readonly property string subtitle: isApp ? (modelData.app.genericName || modelData.app.comment || "") : isFile ? root.pretty(modelData.path) : modelData.kind === "calc" ? "Enter to copy" : "Run command  ·  Shift+Enter to run in a terminal"

                    width: ListView.view.width
                    height: 48
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // positionChanged rather than entered, so the selection doesn't
                    // jump when results move under a stationary mouse while typing
                    onPositionChanged: root.selected = index
                    onClicked: mouse => root.launch(modelData, mouse.modifiers & Qt.ShiftModifier)

                    // App icon, or a symbol for calculator/command rows
                    Item {
                        id: iconBox
                        anchors {
                            left: parent.left
                            leftMargin: 10
                            verticalCenter: parent.verticalCenter
                        }
                        width: 32
                        height: 32

                        IconImage {
                            visible: row.isApp
                            anchors.fill: parent
                            source: row.isApp ? Quickshell.iconPath(row.modelData.app.icon) : ""
                        }
                        Icon {
                            visible: !row.isApp
                            anchors.centerIn: parent
                            name: row.modelData.kind === "calc" ? "calculate" : row.modelData.kind === "file" ? "description" : row.modelData.kind === "dir" ? "folder" : "terminal"
                            font.pixelSize: 26
                            color: row.current ? Theme.colors.primary : Theme.colors.subtext
                        }
                    }

                    Column {
                        anchors {
                            left: iconBox.right
                            leftMargin: 12
                            right: parent.right
                            rightMargin: row.canReveal ? 52 : 10
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 1

                        Text {
                            width: parent.width
                            text: row.title
                            elide: Text.ElideRight
                            color: Theme.colors.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize.medium
                            font.weight: Font.Medium
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: row.subtitle
                            elide: Text.ElideRight
                            color: Theme.colors.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize.tiny
                        }
                    }

                    // Show in file explorer (files only)
                    Rectangle {
                        visible: row.canReveal
                        anchors {
                            right: parent.right
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        width: 32
                        height: 32
                        radius: 8
                        color: revealArea.containsMouse ? Theme.colors.surfaceContainerHigh : "transparent"
                        border.width: revealArea.containsMouse ? 1 : 0
                        border.color: Theme.colors.outline

                        Icon {
                            anchors.centerIn: parent
                            name: "folder_open"
                            font.pixelSize: 22
                            color: revealArea.containsMouse ? Theme.colors.primary : Theme.colors.subtext
                        }

                        MouseArea {
                            id: revealArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.reveal(row.modelData)
                        }
                    }
                }
            }

            Text {
                visible: list.count === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: 8
                bottomPadding: 8
                text: (root.fileMode ? (root.fileQuery === "" ? "Type to search files and folders" : root.busy ? "Searching…" : "No files found") : root.query.trim().startsWith(">") ? "Type a command to run" : "No results").toUpperCase()
                color: Theme.colors.outline
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.tiny
                font.letterSpacing: 2
            }
        }
    }
}
