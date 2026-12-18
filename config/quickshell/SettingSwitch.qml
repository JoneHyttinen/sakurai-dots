import QtQuick

// Rounded-square switch: filled with the accent and a dark knob when on
MouseArea {
    id: sw
    property bool checked: false
    signal toggled(bool value)

    width: 40
    height: 22
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: toggled(!checked)

    Rectangle {
        anchors.fill: parent
        radius: 7
        color: sw.checked ? Theme.colors.primary : "transparent"
        border.width: sw.checked ? 0 : 1
        border.color: sw.containsMouse ? Theme.colors.outline : Theme.colors.outlineVariant
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: sw.checked ? parent.width - width - 3 : 3
        width: 16
        height: 16
        radius: 5
        color: sw.checked ? Theme.colors.primaryText : Theme.colors.outline
        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
}
