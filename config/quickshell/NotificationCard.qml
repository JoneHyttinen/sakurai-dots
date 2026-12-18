import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import Quickshell.Wayland

// One notification: avatar, ◆ marker when new, summary, time, body and the
// app's actions as chips (the first one filled). Used by the popups, the
// bell's popup and the dashboard's Notifications tab.
MouseArea {
    id: card
    required property var notification
    readonly property bool critical: notification.urgency === NotificationUrgency.Critical
    property color background: Theme.colors.surfaceContainer
    property bool outlined: true   // border; off inside the dashboard's group cards
    property bool showApp: true    // app name line; off when grouped by app
    property bool isNew: false
    property bool appInCorner: false  // "VESKTOP · 2M" where the time goes
    property bool toast: false        // a popup: always shows ×, and a bar for the time left
    property bool inHistory: false
    property string timeText: ""
    signal activated

    function iconSource(s) {
        if (!s)
            return "";
        if (s.startsWith("/"))
            return "file://" + s;
        if (s.includes("://"))
            return s;
        return Quickshell.iconPath(s, true);
    }

    function actionList() {
        return Array.from(notification?.actions ?? []);
    }

    // Bring the sending app's window to the front, matched by its
    // desktop entry or app name against the window's app id
    function focusApp() {
        const keys = [notification.desktopEntry, notification.appName].filter(k => k).map(k => k.toLowerCase());
        const w = ToplevelManager.toplevels.values.find(t => {
            const app = (t.appId ?? "").toLowerCase();
            return app !== "" && keys.some(k => app.includes(k) || k.includes(app));
        });
        w?.activate();
    }

    readonly property string imageSource: iconSource(notification.image) || iconSource(notification.appIcon)
    readonly property var extraActions: actionList().filter(a => a.identifier !== "default")

    // Time left before a toast goes away, 0..1 (1 while held)
    property real remaining: 1
    Timer {
        interval: 100
        repeat: true
        running: card.toast
        triggeredOnStart: true
        onTriggered: {
            const p = Notifs.popups.find(e => e.n === card.notification);
            card.remaining = !p || !isFinite(p.until) ? 1 : Math.max(0, Math.min(1, (p.until - Date.now()) / Notifs.timeout));
        }
    }

    width: 360
    height: content.implicitHeight + 28 + (toast ? 14 : 0)
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onEntered: Notifs.hold(notification, true)
    onExited: Notifs.hold(notification, false)
    onClicked: {
        const def = actionList().find(a => a.identifier === "default");
        if (def)
            def.invoke();   // tells Discord to open the message
        focusApp();         // makes sure its window actually comes forward
        Notifs.removePopup(notification);
        card.activated();
    }

    Rectangle {
        anchors.fill: parent
        radius: card.toast ? Theme.radius + 4 : Theme.radius
        color: card.toast ? Qt.alpha(Theme.colors.surface, 0.97) : card.background
        border.width: card.outlined || card.critical || card.toast ? 1 : 0
        border.color: card.critical ? Theme.colors.error : card.toast ? Theme.colors.outline : Theme.colors.outlineVariant
    }

    MouseArea {
        id: toastClose
        visible: card.toast
        anchors {
            right: parent.right
            top: parent.top
            margins: 12
        }
        width: 20
        height: 20
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.removePopup(card.notification)
        Icon {
            anchors.centerIn: parent
            name: "close"
            font.pixelSize: 16
            color: toastClose.containsMouse ? Theme.colors.text : Theme.colors.outline
        }
    }

    Row {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 14
        }
        spacing: 14

        // Avatar / app icon
        ClippingRectangle {
            width: 36
            height: 36
            radius: 9
            color: Theme.colors.surfaceContainerHigh

            Image {
                id: avatar
                anchors.fill: parent
                source: card.imageSource
                sourceSize: Qt.size(72, 72)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            width: parent.width - 50
            spacing: 4

            Mono {
                visible: card.showApp
                width: parent.width - (card.toast ? 24 : 0)
                elide: Text.ElideRight
                text: card.notification.appName.toUpperCase() + (card.toast ? " · " + (card.timeText || "now").toUpperCase() : "")
            }

            // ◆ Summary .............. TIME / ×
            Item {
                width: parent.width
                height: summary.implicitHeight

                Row {
                    anchors {
                        left: parent.left
                        right: corner.left
                        rightMargin: 8
                    }
                    spacing: 8

                    Rectangle {
                        visible: card.isNew
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        rotation: 45
                        antialiasing: true
                        color: Theme.colors.primary
                    }
                    Text {
                        id: summary
                        width: parent.width - (card.isNew ? 14 : 0)
                        text: card.notification.summary
                        elide: Text.ElideRight
                        color: Theme.colors.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize.medium
                        font.weight: Font.Medium
                    }
                }

                // Time, or a close button while hovered
                Item {
                    id: corner
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: Math.max(timeLabel.implicitWidth, 18)
                    height: 18

                    Mono {
                        id: timeLabel
                        visible: !card.containsMouse && !card.toast
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        text: ((card.appInCorner ? card.notification.appName + " · " : "") + card.timeText).toUpperCase()
                        font.letterSpacing: 1
                    }
                    MouseArea {
                        id: closeBtn
                        visible: card.containsMouse && !card.toast
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card.inHistory)
                                card.notification.dismiss();          // remove from history
                            else
                                Notifs.removePopup(card.notification); // just hide the popup
                        }
                        Icon {
                            anchors.centerIn: parent
                            name: "close"
                            font.pixelSize: 16
                            color: closeBtn.containsMouse ? Theme.colors.text : Theme.colors.subtext
                        }
                    }
                }
            }

            Text {
                width: parent.width
                visible: text !== ""
                text: card.notification.body
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Theme.colors.subtext
                font.family: Theme.font
                font.pixelSize: Theme.fontSize.body
            }

            // The app's own actions, e.g. "Reply" or "Mark as read" (below)
            Row {
                visible: card.extraActions.length > 0
                topPadding: 6
                spacing: 8

                Repeater {
                    model: card.extraActions
                    delegate: DashButton {
                        required property var modelData
                        required property int index
                        height: 28
                        padding: 12
                        text: modelData.text
                        filled: index === 0
                        onClicked: {
                            modelData.invoke();
                            Notifs.removePopup(card.notification);
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: card.toast
        anchors {
            left: parent.left
            leftMargin: 14 + 36 + 14
            right: parent.right
            rightMargin: 14
            bottom: parent.bottom
            bottomMargin: 12
        }
        height: 2
        radius: 1
        color: Theme.colors.outlineVariant

        Rectangle {
            width: parent.width * card.remaining
            height: parent.height
            radius: 1
            color: Theme.colors.primary
            Behavior on width { NumberAnimation { duration: 100 } }
        }
    }
}
