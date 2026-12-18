import QtQuick
import Quickshell

// "3 NEW" chip on the bar; click for the notification history
MouseArea {
    id: root
    readonly property var win: QsWindow.window
    readonly property var items: Notifs.history.values.slice().reverse()  // newest first
    readonly property int newCount: items.filter(n => Notifs.isNew(n)).length

    implicitWidth: chip.width
    implicitHeight: chip.height
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
        popup.toggle();
        if (popup.shown) {
            Notifs.unread = 0;
            Notifs.now = Date.now();
        }
    }

    // "3 NEW" filled in the accent; "DND" or "0 NEW" when there's nothing
    readonly property bool hasNew: Notifs.unread > 0 && !Notifs.dnd

    Rectangle {
        id: chip
        anchors.verticalCenter: parent.verticalCenter
        width: chipLabel.implicitWidth + 22
        height: 24
        radius: 7
        color: root.hasNew ? Theme.colors.primary : popup.shown ? Theme.colors.surfaceContainerHigh : "transparent"
        border.width: root.hasNew ? 0 : 1
        border.color: popup.shown ? Qt.alpha(Theme.colors.primary, 0.7) : root.containsMouse ? Theme.colors.outline : Theme.colors.outlineVariant
        Behavior on color { ColorAnimation { duration: 160 } }

        Text {
            id: chipLabel
            anchors.centerIn: parent
            text: Notifs.dnd ? "DND" : Notifs.unread + " NEW"
            color: root.hasNew ? Theme.colors.primaryText : Notifs.dnd ? Theme.colors.text : Theme.colors.outline
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.small
            font.weight: root.hasNew ? Font.Bold : Font.Medium
            font.letterSpacing: 1
        }
    }

    BarPopup {
        id: popup
        anchorItem: root
        barWindow: root.win
        contentWidth: 380
        onShownChanged: if (!shown)
            Notifs.seenAt = Date.now()

        // NOTIFICATIONS · 3 NEW ....... DND  CLEAR ALL
        Item {
            width: parent.width
            height: 30

            Mono {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - headerButtons.width - 10
                elide: Text.ElideRight
                text: "NOTIFICATIONS" + (root.newCount > 0 ? " · " + root.newCount + " NEW" : "")
            }
            Row {
                id: headerButtons
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6

                DashButton {
                    height: 28
                    padding: 10
                    text: "DND"
                    lit: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                DashButton {
                    visible: root.items.length > 0
                    height: 28
                    padding: 10
                    text: "Clear all"
                    onClicked: Notifs.clearAll()
                }
            }
        }

        // History list
        Flickable {
            visible: root.items.length > 0
            width: parent.width
            height: Math.min(list.implicitHeight, 480)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: list
                width: parent.width
                spacing: 8

                Repeater {
                    model: root.items
                    delegate: NotificationCard {
                        required property var modelData
                        notification: modelData
                        inHistory: true
                        outlined: false
                        showApp: false
                        appInCorner: true
                        isNew: Notifs.isNew(modelData)
                        width: list.width
                        background: Theme.colors.surfaceContainer
                        timeText: Notifs.ago(modelData)
                        onActivated: popup.close()
                    }
                }
            }
        }

        // Empty state
        Mono {
            visible: root.items.length === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            topPadding: 24
            bottomPadding: 24
            text: Notifs.dnd ? "DO NOT DISTURB IS ON" : "ALL CLEAR"
        }
    }
}
