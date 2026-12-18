import QtQuick

// Outlined dashboard button with an icon or a mono label.
// filled: the main action (accent); lit: switched on (brighter border).
MouseArea {
    id: btn
    property string icon: ""
    property string text: ""
    property bool filled: false
    property bool lit: false
    property int iconSize: 18
    property int padding: 14

    implicitHeight: 36
    implicitWidth: text !== "" ? content.implicitWidth + padding * 2 : implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Math.min(10, height / 3.2)
        color: btn.filled ? Theme.colors.primary : btn.containsMouse || btn.lit ? Theme.colors.surfaceContainer : "transparent"
        border.width: btn.filled ? 0 : 1
        border.color: btn.lit ? Qt.alpha(Theme.colors.primary, 0.8) : btn.containsMouse ? Theme.colors.outline : Theme.colors.outlineVariant
        opacity: btn.filled && btn.containsMouse ? 0.88 : 1
        scale: btn.pressed ? 0.96 : 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 90 } }
    }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8

        Icon {
            visible: btn.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: btn.icon
            font.pixelSize: btn.iconSize
            color: btn.filled ? Theme.colors.primaryText : btn.lit || btn.containsMouse ? Theme.colors.text : Theme.colors.subtext
        }
        Text {
            id: label
            visible: btn.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: btn.text.toUpperCase()
            color: btn.filled ? Theme.colors.primaryText : btn.lit || btn.containsMouse ? Theme.colors.text : Theme.colors.subtext
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.tiny
            font.weight: btn.filled ? Font.Bold : Font.Medium
            font.letterSpacing: 2
        }
    }
}
