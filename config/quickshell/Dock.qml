import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: root
    required property var modelData
    screen: modelData

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
    readonly property var workspace: monitor?.activeWorkspace ?? null
    readonly property bool emptyWorkspace: workspace !== null && workspace.toplevels.values.length === 0
    // SUPER + D shows it on the focused monitor, over windows
    readonly property bool forced: Panels.dockForced && Hyprland.focusedMonitor?.name === modelData.name
    readonly property bool shown: Config.dock.mode === "always" ? true : Config.dock.mode === "never" ? forced : emptyWorkspace || forced

    // Pinned apps, saved to disk (see DockPins.qml)
    readonly property var pinned: DockPins.ids

    // What an app is, from its desktop categories: a line icon and a short
    // label ("WEB", "TERM"). Games and unknown apps use their own name.
    readonly property var roles: [
        { cats: ["WebBrowser"], icon: "language", label: "WEB" },
        { cats: ["TerminalEmulator"], icon: "terminal", label: "TERM" },
        { cats: ["IDE", "TextEditor", "Development"], icon: "code", label: "CODE" },
        { cats: ["FileManager"], icon: "folder", label: "FILES" },
        { cats: ["InstantMessaging", "Chat", "IRCClient"], icon: "chat_bubble", label: "CHAT" },
        { cats: ["Email"], icon: "mail", label: "MAIL" },
        { cats: ["Music", "Audio", "Player"], icon: "music_note", label: "MUSIC" },
        { cats: ["Video", "TV"], icon: "movie", label: "VIDEO" },
        { cats: ["Game"], icon: "sports_esports", label: "" },
        { cats: ["Graphics", "Photography"], icon: "brush", label: "ART" },
        { cats: ["Office", "WordProcessor", "Spreadsheet"], icon: "description", label: "DOCS" },
        { cats: ["Calculator"], icon: "calculate", label: "CALC" },
        { cats: ["Settings", "System", "Monitor"], icon: "tune", label: "SYS" },
    ]
    // Apps whose desktop files don't say what they are (Vesktop only lists "Network")
    readonly property var roleOverrides: ({
            "vesktop": "Chat",
            "discord": "Chat",
            "webcord": "Chat",
            "equibop": "Chat"
        })
    function roleOf(entry) {
        const id = String(entry?.id ?? "").toLowerCase();
        const cats = roleOverrides[id] ? [roleOverrides[id]] : Array.from(entry?.categories ?? []);
        return roles.find(r => r.cats.some(c => cats.includes(c))) ?? null;
    }
    // "Visual Studio Code" → "VISUAL"; the first word, kept short
    function shortName(name) {
        return String(name ?? "").split(/[\s\-_.]+/)[0].toUpperCase().slice(0, 7);
    }

    // Set from shell.qml; the dock's "all apps" button opens it
    property var launcher: null

    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: 640  // room above the dock for tooltips, previews and the menu
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    // In "always" mode, keep windows from going under the dock
    exclusiveZone: Config.dock.mode === "always" ? dock.height + 6 : 0
    WlrLayershell.namespace: "qs-dock"
    mask: Region {
        item: dock
        Region {
            item: previews.visible ? previews : null
        }
        Region {
            item: menu.visible ? menu : null
        }
    }

    // ── Matching windows to apps ─────────────────────────────

    // "org.kde.dolphin" and "Org-KDE-Dolphin" both become "orgkdedolphin"
    function norm(s) {
        return (s ?? "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    // Open windows that belong to a desktop entry
    function windowsFor(entry) {
        if (!entry)
            return [];
        const keys = [entry.id, entry.startupClass, entry.name].map(norm).filter(k => k !== "");
        return ToplevelManager.toplevels.values.filter(t => keys.includes(norm(t.appId)));
    }

    readonly property var pinnedEntries: {
        DesktopEntries.applications.values;  // re-run once .desktop files are scanned
        return pinned.map(id => DesktopEntries.byId(id)).filter(e => e !== null);
    }

    // Session order of running (unpinned) apps, by normalized app id
    property var runningOrder: []

    // Running apps that aren't pinned, one per app, in the order you dragged them
    readonly property var running: {
        const claimed = new Set();
        for (const e of pinnedEntries)
            for (const w of windowsFor(e))
                claimed.add(w);

        const seen = new Set();
        const out = [];
        for (const t of ToplevelManager.toplevels.values) {
            const key = norm(t.appId);
            if (key === "" || claimed.has(t) || seen.has(key))
                continue;
            seen.add(key);
            out.push({
                appId: t.appId,
                entry: DesktopEntries.heuristicLookup(t.appId)
            });
        }

        const rank = k => {
            const i = runningOrder.indexOf(k);
            return i === -1 ? runningOrder.length : i;
        };
        return out.map((r, i) => ({
                    r: r,
                    i: i
                })).sort((a, b) => (rank(norm(a.r.appId)) - rank(norm(b.r.appId))) || (a.i - b.i)).map(x => x.r);
    }

    // ── Drag to reorder ──────────────────────────────────────

    readonly property int itemWidth: Config.dock.labels === "none" ? 46 : 58
    readonly property int itemHeight: Config.dock.labels === "none" ? 46 : 52
    readonly property int slotWidth: itemWidth + 6  // tile width + row spacing
    property string dragGroup: ""        // "pinned" or "running" while dragging
    property int dragFrom: -1
    property int dragTo: -1

    function movePinned(from, to) {
        const ids = pinnedEntries.map(e => e.id);
        const [moved] = ids.splice(from, 1);
        ids.splice(to, 0, moved);
        // Keep pinned ids that aren't shown (e.g. uninstalled apps) at the end
        const rest = DockPins.ids.filter(i => !ids.includes(i));
        DockPins.setOrder(ids.concat(rest));
    }

    function moveRunning(from, to) {
        const keys = running.map(r => norm(r.appId));
        const [moved] = keys.splice(from, 1);
        keys.splice(to, 0, moved);
        runningOrder = keys;
    }

    // ── Hover previews ───────────────────────────────────────

    property var hovered: null      // dock icon under the mouse
    property var previewFor: null   // dock icon whose window previews are showing

    // Short delay, so the mouse can travel from the icon into the previews
    Timer {
        id: previewHide
        interval: 250
        onTriggered: if (!root.hovered && !previewHover.hovered)
            root.previewFor = null
    }

    // ── Right-click menu ─────────────────────────────────────

    property var menuFor: null  // dock icon whose right-click menu is open

    function openMenu(it) {
        previewFor = null;
        menuFor = it;
        menuGrabDelay.restart();
    }
    function closeMenu() {
        menuFor = null;
        menuGrab.active = false;
    }
    onShownChanged: if (!shown)
        closeMenu()

    // Close the menu when clicking anywhere else
    HyprlandFocusGrab {
        id: menuGrab
        windows: [root]
        onCleared: root.closeMenu()
    }
    Timer {
        id: menuGrabDelay
        interval: 50
        onTriggered: menuGrab.active = root.menuFor !== null
    }

    // Menu entries for a dock icon; { separator: true } draws a divider
    function menuItems(it) {
        const out = [];
        const e = it.entry;

        if (e) {
            for (const a of Array.from(e.actions ?? []))
                out.push({
                    icon: "arrow_outward",
                    label: a.name,
                    run: () => a.execute()
                });
            out.push({
                icon: "add",
                label: "New window",
                run: () => e.execute()
            });
        }

        if (it.windows.length >= 2) {
            out.push({
                separator: true
            });
            for (const w of it.windows)
                out.push({
                    icon: "select_window",
                    label: w.title || "Window",
                    run: () => w.activate()
                });
        }

        if (it.windows.length > 0 || e)
            out.push({
                separator: true
            });

        if (it.windows.length > 0) {
            out.push({
                icon: "close",
                label: it.windows.length > 1 ? "Close all windows" : "Close window",
                run: () => it.windows.forEach(w => w.close())
            });
        }
        if (e) {
            const isPinned = DockPins.isPinned(e.id);
            out.push({
                icon: isPinned ? "keep_off" : "keep",
                label: isPinned ? "Unpin" : "Pin to dock",
                run: () => DockPins.toggle(e.id)
            });
        }
        return out;
    }

    // ── One dock icon ────────────────────────────────────────

    component DockItem: MouseArea {
        id: item
        property var entry: null
        property var windows: []
        property string fallbackIcon: ""   // app id, for apps without a desktop entry
        property int cycle: 0
        readonly property string label: entry?.name ?? fallbackIcon
        readonly property var role: root.roleOf(entry)
        // Line icon to draw, or "" to use the app's own icon
        readonly property string lineIcon: Config.dock.iconStyle === "line" && role ? role.icon : ""
        readonly property string shortLabel: Config.dock.labels === "none" ? "" : Config.dock.labels === "role" && role && role.label !== "" ? role.label : root.shortName(label)
        readonly property bool running: windows.length > 0

        // Reordering
        property string group: ""   // "pinned" or "running"
        property int slot: 0        // position within the group
        property int groupCount: 0
        property real pressSceneX: 0
        property real dragDx: 0
        property bool dragging: false
        property bool wasDragged: false
        property bool dropping: false   // gliding into its slot after release
        property real dropX: 0

        // How far this icon moves aside while another icon is dragged past it
        readonly property real shift: {
            if (dragging || dropping || root.dragGroup !== group)
                return 0;
            const f = root.dragFrom, t = root.dragTo;
            if (f < t && slot > f && slot <= t)
                return -root.slotWidth;
            if (f > t && slot >= t && slot < f)
                return root.slotWidth;
            return 0;
        }

        // Where the icon is drawn: under the mouse while dragging, gliding while
        // dropping, otherwise moved aside to make room for another icon
        readonly property real offsetX: dragging ? dragDx : dropping ? dropX : shift
        property real shownX: offsetX
        Behavior on shownX {
            enabled: !item.dragging && !item.dropping
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
        }

        width: root.itemWidth
        height: root.itemHeight
        z: dragging || dropping ? 10 : 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        transform: Translate {
            x: item.shownX
        }

        onPressed: mouse => {
            pressSceneX = mapToItem(null, mouse.x, 0).x;
            wasDragged = false;
        }

        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || group === "" || dropping)
                return;

            const dx = mapToItem(null, mouse.x, 0).x - pressSceneX;

            // Start dragging after a few pixels, so normal clicks still work
            if (!dragging && Math.abs(dx) > 8) {
                dragging = true;
                wasDragged = true;
                root.previewFor = null;
                root.dragGroup = group;
                root.dragFrom = slot;
                root.dragTo = slot;
            }
            if (dragging) {
                dragDx = dx;
                root.dragTo = Math.max(0, Math.min(groupCount - 1, slot + Math.round(dragDx / root.slotWidth)));
            }
        }

        onReleased: {
            if (!dragging)
                return;
            // Glide from the mouse position into the target slot...
            dropX = dragDx;
            dropping = true;
            dragging = false;
            dropAnim.to = (root.dragTo - root.dragFrom) * root.slotWidth;
            dropAnim.restart();
        }

        NumberAnimation {
            id: dropAnim
            target: item
            property: "dropX"
            duration: 180
            easing.type: Easing.OutCubic
            onFinished: item.finishDrop()
        }

        // ...then save the new order. Everything is already drawn in its final
        // place, so rebuilding the dock causes no visible jump.
        function finishDrop() {
            const from = root.dragFrom, to = root.dragTo, g = group;
            dropping = false;
            dropX = 0;
            dragDx = 0;
            root.dragGroup = "";
            root.dragFrom = -1;
            root.dragTo = -1;
            if (from !== to) {
                if (g === "pinned")
                    root.movePinned(from, to);
                else
                    root.moveRunning(from, to);
            }
        }

        onContainsMouseChanged: {
            if (dragging || dropping)
                return;
            if (containsMouse) {
                root.hovered = item;
                root.previewFor = (Config.performance.windowPreviews && windows.length >= 2 && root.menuFor === null) ? item : null;
            } else {
                if (root.hovered === item)
                    root.hovered = null;
                previewHide.restart();
            }
        }

        onClicked: mouse => {
            if (wasDragged)
                return;  // a drag isn't a click
            if (mouse.button === Qt.RightButton) {
                root.openMenu(item);
                return;
            }
            Panels.dockForced = false;
            root.previewFor = null;
            // Middle-click, or nothing running: start the app
            if (mouse.button === Qt.MiddleButton || windows.length === 0) {
                entry?.execute();
                return;
            }
            // Otherwise focus its windows, cycling on repeated clicks
            windows[cycle % windows.length].activate();
            cycle++;
        }

        // The tile: filled in the accent while the app runs, outlined on hover
        Rectangle {
            id: tile
            anchors.fill: parent
            radius: 11
            color: item.running ? Theme.colors.primary : item.containsMouse || item.dragging || item.dropping ? Theme.colors.surfaceContainer : "transparent"
            border.width: item.running ? 0 : 1
            border.color: item.containsMouse || item.dragging || item.dropping ? Theme.colors.outline : "transparent"
            scale: item.dragging || item.dropping ? 1.08 : item.pressed ? 0.94 : 1
            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            readonly property color ink: item.running ? Theme.colors.primaryText : item.containsMouse ? Theme.colors.text : Theme.colors.subtext

            Item {
                id: glyph
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: item.shortLabel !== "" ? -7 : 0
                }
                width: 22
                height: 22

                Icon {
                    visible: item.lineIcon !== ""
                    anchors.centerIn: parent
                    name: item.lineIcon
                    font.pixelSize: 21
                    color: tile.ink
                }
                IconImage {
                    visible: item.lineIcon === ""
                    anchors.centerIn: parent
                    implicitSize: 22
                    source: Quickshell.iconPath(item.entry?.icon || item.fallbackIcon, "application-x-executable")
                }
            }

            Text {
                visible: item.shortLabel !== ""
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: glyph.bottom
                    topMargin: 3
                }
                text: item.shortLabel
                color: tile.ink
                font.family: Theme.monoFont
                font.pixelSize: Math.round(9 * Theme.fontScale)
                font.weight: item.running ? Font.Bold : Font.Medium
                font.letterSpacing: 1.5
            }
        }

        // More than one window: a small count in the corner
        Text {
            visible: item.windows.length > 1
            anchors {
                right: parent.right
                top: parent.top
                margins: 4
            }
            text: item.windows.length
            color: item.running ? Theme.colors.primaryText : Theme.colors.subtext
            font.family: Theme.monoFont
            font.pixelSize: Math.round(8 * Theme.fontScale)
            font.weight: Font.Bold
            opacity: 0.7
        }

        // Tooltip with the app's name (not while dragging, previews or the menu are showing)
        Rectangle {
            visible: item.containsMouse && !item.dragging && !item.dropping && item.label !== "" && item.label.toUpperCase() !== item.shortLabel && root.previewFor !== item && root.menuFor !== item
            anchors {
                bottom: parent.top
                bottomMargin: 14
                horizontalCenter: parent.horizontalCenter
            }
            width: tip.implicitWidth + 20
            height: 26
            radius: 8
            color: Theme.colors.surface
            border.width: 1
            border.color: Theme.colors.outlineVariant

            Text {
                id: tip
                anchors.centerIn: parent
                text: item.label.toUpperCase()
                color: Theme.colors.text
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.tiny
                font.letterSpacing: 1.5
            }
        }
    }

    // ── The dock ─────────────────────────────────────────────

    Rectangle {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        width: row.implicitWidth + 16
        height: root.itemHeight + 16
        radius: Theme.radius + 6
        color: Qt.alpha(Theme.colors.surface, Math.max(0.92, Config.appearance.panelOpacity))
        border.width: 1
        border.color: Theme.colors.outlineVariant

        // Floats just above the frame when shown; slides down out of view when hidden
        y: root.shown ? parent.height - height - 6 : parent.height + 8
        Behavior on y {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6

            // All apps (launcher)
            MouseArea {
                id: launcherButton
                visible: root.launcher !== null
                anchors.verticalCenter: parent.verticalCenter
                width: root.itemWidth
                height: root.itemHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launcher.toggle(root.screen)

                Rectangle {
                    anchors.fill: parent
                    radius: 11
                    color: launcherButton.containsMouse ? Theme.colors.surfaceContainer : "transparent"
                    border.width: 1
                    border.color: launcherButton.containsMouse ? Theme.colors.outline : "transparent"
                    scale: launcherButton.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 150 } }
                }
                Icon {
                    id: appsIcon
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        verticalCenter: parent.verticalCenter
                        verticalCenterOffset: Config.dock.labels !== "none" ? -7 : 0
                    }
                    name: "grid_view"
                    font.pixelSize: 21
                    color: launcherButton.containsMouse ? Theme.colors.text : Theme.colors.subtext
                }
                Text {
                    visible: Config.dock.labels !== "none"
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: appsIcon.bottom
                        topMargin: 2
                    }
                    text: "APPS"
                    color: appsIcon.color
                    font.family: Theme.monoFont
                    font.pixelSize: Math.round(9 * Theme.fontScale)
                    font.letterSpacing: 1.5
                }
            }

            Rectangle {
                visible: root.launcher !== null
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: root.itemHeight - 16
                color: Theme.colors.outlineVariant
            }

            // Pinned apps
            Repeater {
                model: root.pinnedEntries
                delegate: DockItem {
                    required property var modelData
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    entry: modelData
                    windows: root.windowsFor(modelData)
                    group: "pinned"
                    slot: index
                    groupCount: root.pinnedEntries.length
                }
            }

            // Running apps that aren't pinned
            Rectangle {
                visible: Config.dock.showRunning && root.running.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: root.itemHeight - 16
                color: Theme.colors.outlineVariant
            }

            Repeater {
                model: Config.dock.showRunning ? root.running : []
                delegate: DockItem {
                    required property var modelData
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    entry: modelData.entry
                    fallbackIcon: modelData.appId
                    windows: ToplevelManager.toplevels.values.filter(t => root.norm(t.appId) === root.norm(modelData.appId))
                    group: "running"
                    slot: index
                    groupCount: root.running.length
                }
            }
        }
    }

    // ── Window previews ──────────────────────────────────────

    Rectangle {
        id: previews
        readonly property var target: root.previewFor

        visible: target !== null && root.shown
        width: previewRow.implicitWidth + 16
        height: previewRow.implicitHeight + 16
        radius: Theme.radius
        color: Theme.colors.surface
        border.width: 1
        border.color: Theme.colors.outlineVariant

        // Centred above the hovered icon, kept on screen
        x: target ? Math.max(8, Math.min(root.width - width - 8, target.mapToItem(null, target.width / 2, 0).x - width / 2)) : 0
        y: dock.y - height - 10

        HoverHandler {
            id: previewHover
            onHoveredChanged: if (!hovered)
                previewHide.restart()
        }

        Row {
            id: previewRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: previews.target ? previews.target.windows : []
                delegate: MouseArea {
                    id: pv
                    required property var modelData  // a window
                    width: 220
                    height: shot.height + title.height + 16
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        modelData.activate();
                        root.previewFor = null;
                        Panels.dockForced = false;
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.colors.surfaceContainerHigh
                        opacity: pv.containsMouse ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 120
                            }
                        }
                    }

                    ScreencopyView {
                        id: shot
                        anchors {
                            top: parent.top
                            topMargin: 6
                            horizontalCenter: parent.horizontalCenter
                        }
                        captureSource: pv.modelData
                        live: true
                        constraintSize: Qt.size(208, 130)
                    }

                    Text {
                        id: title
                        anchors {
                            top: shot.bottom
                            topMargin: 4
                            left: parent.left
                            leftMargin: 8
                            right: parent.right
                            rightMargin: 8
                        }
                        text: pv.modelData.title
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.colors.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize.small
                    }
                }
            }
        }
    }

    // ── Right-click menu ─────────────────────────────────────

    Rectangle {
        id: menu
        readonly property var target: root.menuFor
        readonly property var items: target ? root.menuItems(target) : []
        // Never taller than the space above the dock
        readonly property real maxHeight: dock.y - 20

        visible: target !== null && root.shown
        width: 250
        height: Math.min(menuCol.implicitHeight + 16, maxHeight)
        radius: Theme.radius
        color: Theme.colors.surface
        border.width: 1
        border.color: Theme.colors.outlineVariant

        // Centred above the icon, kept on screen
        x: target ? Math.max(8, Math.min(root.width - width - 8, target.mapToItem(null, target.width / 2, 0).x - width / 2)) : 0
        y: dock.y - height - 10

        // Scrolls when the menu has more entries than fit
        Flickable {
            anchors {
                fill: parent
                margins: 8
            }
            contentHeight: menuCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: menuCol
                width: parent.width
                spacing: 2

                Text {
                    width: parent.width
                    leftPadding: 10
                    topPadding: 4
                    bottomPadding: 4
                    text: (menu.target?.label ?? "").toUpperCase()
                    elide: Text.ElideRight
                    color: Theme.colors.outline
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.tiny
                    font.letterSpacing: 2
                }

                Repeater {
                    model: menu.items
                    delegate: Item {
                        id: entry
                        required property var modelData
                        width: menuCol.width
                        height: modelData.separator ? 9 : 36

                        Rectangle {
                            visible: entry.modelData.separator === true
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: Theme.colors.outlineVariant
                        }

                        MenuRow {
                            visible: entry.modelData.separator !== true
                            anchors.fill: parent
                            icon: entry.modelData.icon ?? ""
                            label: entry.modelData.label ?? ""
                            onClicked: {
                                entry.modelData.run();
                                root.closeMenu();
                                Panels.dockForced = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
