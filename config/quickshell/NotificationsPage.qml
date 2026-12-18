import QtQuick
import Quickshell
import Quickshell.Widgets

// Notifications tab: a summary line, then one bordered card per app, laid
// out in two columns. Each group shows two notifications until expanded.
Item {
    id: page
    property bool active: false   // true while this tab is showing
    property var dashboard: null  // closed after opening a notification
    property var expanded: ({})   // app name -> true when its group shows everything

    readonly property int perGroup: 2

    // Looking at the tab counts as reading: the bar's counter resets now, and
    // the "new" markers clear the next time the tab is opened
    onActiveChanged: {
        if (active) {
            Notifs.unread = 0;
            Notifs.now = Date.now();
        } else {
            Notifs.seenAt = Date.now();
        }
    }

    // Newest first, grouped by app; groups ordered by their newest notification
    readonly property var groups: {
        const out = [];
        const index = {};
        for (const n of Notifs.history.values.slice().reverse()) {
            const key = n.appName || "Other";
            if (index[key] === undefined) {
                index[key] = out.length;
                out.push({ app: key, entry: n.desktopEntry, items: [] });
            }
            out[index[key]].items.push(n);
        }
        return out;
    }
    readonly property int total: Notifs.history.values.length
    readonly property int newCount: Notifs.history.values.filter(n => Notifs.isNew(n)).length

    // Two columns, each group going to the shorter one (by rough height)
    readonly property var columns: {
        const cols = [[], []];
        const h = [0, 0];
        for (const g of groups) {
            const shown = expanded[g.app] ? g.items.length : Math.min(perGroup, g.items.length);
            const c = h[0] <= h[1] ? 0 : 1;
            cols[c].push(g);
            h[c] += 1 + shown * 1.6 + (g.items.length > perGroup ? 0.5 : 0);
        }
        return cols;
    }

    function clearGroup(g) {
        g.items.slice().forEach(n => n.dismiss());
    }

    function toggleExpanded(app) {
        const e = Object.assign({}, expanded);
        e[app] = !e[app];
        expanded = e;
    }

    // Right of the tab bar: Do Not Disturb and Clear all
    property Component headerRight: Component {
        Row {
            spacing: 10

            MouseArea {
                id: dndBtn
                width: dndRow.implicitWidth + 28
                height: 32
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.dnd = !Notifs.dnd

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: dndBtn.containsMouse ? Theme.colors.surfaceContainer : "transparent"
                    border.width: 1
                    border.color: Notifs.dnd ? Qt.alpha(Theme.colors.primary, 0.8) : Theme.colors.outlineVariant
                }
                Row {
                    id: dndRow
                    anchors.centerIn: parent
                    spacing: 12

                    Mono {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "DND"
                        color: Notifs.dnd ? Theme.colors.text : Theme.colors.subtext
                    }
                    // Little switch
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 14
                        radius: 7
                        color: Notifs.dnd ? Theme.colors.primary : Theme.colors.surfaceContainerHigh

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Notifs.dnd ? parent.width - width - 3 : 3
                            width: 8
                            height: 8
                            radius: 4
                            color: Notifs.dnd ? Theme.colors.primaryText : Theme.colors.outline
                            Behavior on x { NumberAnimation { duration: 140 } }
                        }
                    }
                }
            }
            DashButton {
                visible: page.total > 0
                height: 32
                text: "Clear all"
                onClicked: Notifs.clearAll()
            }
        }
    }

    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 16

        // ◆ 6 NOTIFICATIONS · 3 NEW
        Row {
            spacing: 10
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                rotation: 45
                antialiasing: true
                color: page.newCount > 0 ? Theme.colors.primary : Theme.colors.outline
            }
            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: page.total === 0 ? "NO NOTIFICATIONS" : page.total + (page.total === 1 ? " NOTIFICATION" : " NOTIFICATIONS") + (page.newCount > 0 ? " · " + page.newCount + " NEW" : "")
            }
        }

        // ── Nothing here ─────────────────────────────────
        DashCard {
            visible: page.total === 0
            width: parent.width

            Item {
                width: parent.width
                height: 120

                Mono {
                    anchors.centerIn: parent
                    text: Notifs.dnd ? "DO NOT DISTURB IS ON" : "ALL CLEAR"
                }
            }
        }

        // ── Groups ───────────────────────────────────────
        Flickable {
            visible: page.total > 0
            width: parent.width
            height: Math.min(columnsRow.implicitHeight, 520)
            contentHeight: columnsRow.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: columnsRow
                width: parent.width
                spacing: 14

                Repeater {
                    model: page.columns
                    delegate: Column {
                        id: column
                        required property var modelData
                        width: (columnsRow.width - columnsRow.spacing) / 2
                        spacing: 14

                        Repeater {
                            model: column.modelData
                            delegate: DashCard {
                                id: group
                                required property var modelData
                                readonly property bool showAll: page.expanded[modelData.app] === true
                                readonly property var shownItems: showAll ? modelData.items : modelData.items.slice(0, page.perGroup)
                                readonly property var entry: DesktopEntries.heuristicLookup(modelData.entry || modelData.app)

                                width: column.width
                                padding: 12
                                spacing: 10

                                // App header
                                Item {
                                    width: parent.width
                                    height: 28

                                    Row {
                                        anchors {
                                            left: parent.left
                                            leftMargin: 4
                                            verticalCenter: parent.verticalCenter
                                        }
                                        spacing: 12

                                        Rectangle {
                                            width: 24
                                            height: 24
                                            radius: 7
                                            color: Theme.colors.surfaceContainer

                                            IconImage {
                                                id: appIcon
                                                anchors.centerIn: parent
                                                implicitSize: 16
                                                source: group.entry ? Quickshell.iconPath(group.entry.icon, true) : ""
                                                visible: source !== ""
                                            }
                                            Text {
                                                visible: !appIcon.visible
                                                anchors.centerIn: parent
                                                text: group.modelData.app.charAt(0).toUpperCase()
                                                color: Theme.colors.subtext
                                                font.family: Theme.monoFont
                                                font.pixelSize: Theme.fontSize.tiny
                                                font.weight: Font.Bold
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: group.modelData.app.toUpperCase()
                                            color: Theme.colors.text
                                            font.family: Theme.monoFont
                                            font.pixelSize: Theme.fontSize.small
                                            font.letterSpacing: 2
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: group.modelData.items.length
                                            color: Theme.colors.outline
                                            font.family: Theme.monoFont
                                            font.pixelSize: Theme.fontSize.small
                                        }
                                    }

                                    MouseArea {
                                        id: clearGroupBtn
                                        anchors {
                                            right: parent.right
                                            rightMargin: 6
                                            verticalCenter: parent.verticalCenter
                                        }
                                        width: clearLabel.implicitWidth
                                        height: parent.height
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: page.clearGroup(group.modelData)

                                        Mono {
                                            id: clearLabel
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "CLEAR"
                                            color: clearGroupBtn.containsMouse ? Theme.colors.text : Theme.colors.outline
                                        }
                                    }
                                }

                                // Notifications
                                Repeater {
                                    model: group.shownItems
                                    delegate: NotificationCard {
                                        required property var modelData
                                        notification: modelData
                                        inHistory: true
                                        outlined: false
                                        showApp: false
                                        isNew: Notifs.isNew(modelData)
                                        width: group.width - group.padding * 2
                                        background: Theme.colors.surfaceContainer
                                        timeText: Notifs.ago(modelData)
                                        onActivated: page.dashboard?.close()
                                    }
                                }

                                // Expand / collapse
                                MouseArea {
                                    id: moreBtn
                                    visible: group.modelData.items.length > page.perGroup
                                    width: parent.width
                                    height: 28
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.toggleExpanded(group.modelData.app)

                                    Mono {
                                        anchors.centerIn: parent
                                        text: group.showAll ? "▴ SHOW LESS" : "▾ SHOW " + (group.modelData.items.length - page.perGroup) + " MORE"
                                        color: moreBtn.containsMouse ? Theme.colors.text : Theme.colors.outline
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
