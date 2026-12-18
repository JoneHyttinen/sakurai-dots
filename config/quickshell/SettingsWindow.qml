import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Settings window: sidebar (title, search, pages, the machine) and the
// current page with a serif title. Searching lists matching settings from
// every page; clicking one jumps there and highlights it.
FloatingWindow {
    id: win
    title: "Quickshell Settings"
    visible: false
    implicitWidth: 1060
    implicitHeight: 700
    color: Theme.colors.surface

    property int page: 0
    property var picker: null  // set from shell.qml
    property string query: ""
    property string osName: ""

    readonly property var pages: [
        { icon: "palette", label: "Appearance" },
        { icon: "notifications", label: "Notifications" },
        { icon: "dock_to_bottom", label: "Dock" },
        { icon: "toolbar", label: "Bar" },
        { icon: "wallpaper", label: "Wallpaper & theme" },
        { icon: "grid_view", label: "Hyprland" },
        { icon: "apps", label: "Default apps" },
        { icon: "tune", label: "Config" },
        { icon: "info", label: "About" },
    ]

    function pad2(n) {
        return (n < 10 ? "0" : "") + n;
    }

    // Every SettingRow under an item, with the page it's on
    function collect(item, pageIndex, out) {
        for (const c of item.children) {
            if (c.isSettingRow === true && c.label)
                out.push({ page: pageIndex, row: c, label: c.label, description: c.description ?? "" });
            collect(c, pageIndex, out);
        }
        return out;
    }
    readonly property var results: {
        const q = query.trim().toLowerCase();
        if (q === "")
            return [];
        const out = [];
        for (let i = 0; i < stack.children.length; i++)
            collect(stack.children[i], i, out);
        return out.filter(r => (r.label + " " + r.description + " " + pages[r.page].label).toLowerCase().includes(q)).slice(0, 40);
    }

    function jumpTo(r) {
        query = "";
        search.text = "";
        page = r.page;
        // Wait for the page to lay out, then scroll to the row and flash it
        Qt.callLater(() => {
            const y = r.row.mapToItem(content, 0, 0).y;
            flick.contentY = Math.max(0, Math.min(y - 120, flick.contentHeight - flick.height));
            r.row.flash();
        });
    }

    function open() {
        visible = false;
        visible = true;
    }

    // SUPER + comma: qs ipc call settings toggle
    // Always opens: if the window was closed by Hyprland, `visible` can still
    // read true, so reset it first, which brings the window back either way.
    IpcHandler {
        target: "settings"
        function toggle(): void {
            win.open();
        }
        // Open with a search filled in
        function find(text: string): void {
            win.open();
            search.text = text;
        }
    }

    // Settings button on the bar
    Connections {
        target: Panels
        function onSettingsOpen() {
            win.open();
        }
    }

    FileView {
        path: "/etc/os-release"
        onLoaded: win.osName = (text().match(/^ID=(.*)$/m)?.[1] ?? "").replace(/"/g, "").toUpperCase()
    }

    // Escape clears the search, or closes the window (wherever focus is)
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: {
            if (search.text !== "")
                search.text = "";
            else
                win.visible = false;
        }
    }

    // ── Sidebar ──────────────────────────────────────────
    Item {
        id: sidebar
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
        }
        width: 280

        Rectangle {
            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }
            width: 1
            color: Theme.colors.outlineVariant
        }

        Column {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 18
                rightMargin: 19
                topMargin: 24
            }
            spacing: 6

            // SETTINGS ............ ESC
            Item {
                width: parent.width
                height: 24

                Text {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: "SETTINGS"
                    color: Theme.colors.text
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.medium
                    font.weight: Font.Bold
                    font.letterSpacing: 4
                }
                Mono {
                    anchors {
                        right: parent.right
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    text: "ESC"
                }
            }

            Item {
                width: 1
                height: 8
            }

            // Search
            Rectangle {
                width: parent.width
                height: 40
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
                    name: "search"
                    font.pixelSize: 18
                    color: Theme.colors.outline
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
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize.body
                    clip: true
                    onTextChanged: win.query = text
                    onAccepted: if (win.results.length > 0)
                        win.jumpTo(win.results[0])

                    Text {
                        visible: search.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search settings"
                        color: Theme.colors.outline
                        font: search.font
                    }
                }
            }

            Item {
                width: 1
                height: 10
            }

            Repeater {
                model: win.pages
                delegate: MouseArea {
                    id: nav
                    required property var modelData
                    required property int index
                    readonly property bool active: win.page === index && win.query === ""

                    width: parent.width
                    height: 40
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        search.text = "";
                        win.page = index;
                        flick.contentY = 0;
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.colors.surfaceContainer
                        opacity: nav.active ? 1 : nav.containsMouse ? 0.5 : 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                    Row {
                        anchors {
                            left: parent.left
                            leftMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 14
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: nav.modelData.icon
                            font.pixelSize: 19
                            color: nav.active ? Theme.colors.text : Theme.colors.outline
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: nav.modelData.label
                            color: nav.active ? Theme.colors.text : Theme.colors.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize.medium
                        }
                    }
                    Rectangle {
                        visible: nav.active
                        anchors {
                            right: parent.right
                            rightMargin: 16
                            verticalCenter: parent.verticalCenter
                        }
                        width: 6
                        height: 6
                        rotation: 45
                        antialiasing: true
                        color: Theme.colors.primary
                    }
                }
            }
        }

        // The machine these settings belong to
        Column {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 18
                rightMargin: 19
            }
            spacing: 16

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.colors.outlineVariant
            }
            Row {
                leftPadding: 6
                spacing: 14

                Seal {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 32
                    visible: Config.appearance.sealText !== ""
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: sidebar.width - 37 - 6 - 46
                    spacing: 3
                    Text {
                        text: Host.laptop ? "LAPTOP" : "DESKTOP"
                        color: Theme.colors.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontSize.small
                        font.letterSpacing: 2
                    }
                    Mono {
                        width: parent.width
                        elide: Text.ElideRight
                        font.letterSpacing: 1.5
                        text: (win.osName !== "" ? win.osName + " · " : "") + "PER MACHINE"
                    }
                }
            }
        }
    }

    // ── Current page ─────────────────────────────────────
    Flickable {
        id: flick
        anchors {
            left: sidebar.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        contentHeight: content.implicitHeight + 72
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: content
            x: 40
            y: 36
            width: parent.width - 80
            spacing: 24

            // ◆ 01 / 09, the title, and where the settings are saved
            Item {
                width: parent.width
                height: titleCol.implicitHeight

                Column {
                    id: titleCol
                    spacing: 6

                    Row {
                        spacing: 10
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7
                            height: 7
                            rotation: 45
                            antialiasing: true
                            color: Theme.colors.primary
                        }
                        Mono {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.query !== "" ? "SEARCH" : win.pad2(win.page + 1) + " / " + win.pad2(win.pages.length)
                        }
                    }
                    Text {
                        text: win.query !== "" ? win.results.length + (win.results.length === 1 ? " result" : " results") : win.pages[win.page].label
                        color: Theme.colors.text
                        font.family: Theme.serifFont
                        font.pixelSize: Math.round(40 * Theme.fontScale)
                        font.weight: Font.Medium
                    }
                }

                Mono {
                    id: savedNote
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        bottomMargin: 10
                    }
                    text: "SAVED · SETTINGS/" + Host.name.toUpperCase() + ".JSON"
                    // Lights up briefly after each save
                    property bool justSaved: false
                    color: justSaved ? Theme.colors.primary : Theme.colors.outline
                    Behavior on color { ColorAnimation { duration: 400 } }

                    Connections {
                        target: Config
                        function onSavedAtChanged() {
                            savedNote.justSaved = true;
                            fade.restart();
                        }
                    }
                    Timer {
                        id: fade
                        interval: 1500
                        onTriggered: savedNote.justSaved = false
                    }
                }
            }

            // Search results
            Column {
                visible: win.query !== ""
                width: parent.width
                spacing: 8

                Repeater {
                    model: win.results
                    delegate: MouseArea {
                        id: res
                        required property var modelData
                        width: parent.width
                        height: resCol.implicitHeight + 24
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.jumpTo(modelData)

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius
                            color: res.containsMouse ? Theme.colors.surfaceContainer : "transparent"
                            border.width: 1
                            border.color: Theme.colors.outlineVariant
                        }
                        Column {
                            id: resCol
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 18
                                rightMargin: 18
                            }
                            spacing: 3
                            Mono {
                                text: win.pages[res.modelData.page].label.toUpperCase()
                            }
                            Text {
                                text: res.modelData.label
                                color: Theme.colors.text
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize.medium
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: text !== ""
                                width: parent.width
                                elide: Text.ElideRight
                                text: res.modelData.description
                                color: Theme.colors.subtext
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize.small
                            }
                        }
                    }
                }

                Mono {
                    visible: win.results.length === 0
                    topPadding: 20
                    text: "NOTHING MATCHES “" + win.query.toUpperCase() + "”"
                }
            }

            StackLayout {
                id: stack
                visible: win.query === ""
                width: parent.width
                height: children[currentIndex]?.implicitHeight ?? 0
                currentIndex: win.page

                AppearancePage {}
                NotificationSettingsPage {}
                DockSettingsPage {}
                BarSettingsPage {}
                WallpaperSettingsPage {
                    picker: win.picker
                    targetScreen: win.screen
                }
                HyprlandSettingsPage {}
                AppsSettingsPage {}
                ConfigPage {}
                AboutPage {
                    active: win.visible && win.page === 8
                }
            }
        }
    }
}
