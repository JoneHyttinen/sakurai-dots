import QtQuick

// A workspace marker in the rail's style: "diamonds", "dots", "squares" or
// "rings". Filled = has windows (rings stay hollow until active).
Item {
    id: mark
    property string kind: "diamonds"
    property real size: 8
    property bool filled: true
    property bool active: false
    property color color: Theme.colors.text

    readonly property bool hollow: kind === "rings" ? !active : !filled
    readonly property real drawn: kind === "diamonds" ? size : kind === "rings" ? size + 2 : size + 1

    width: Math.ceil(size * 1.42) + 2
    height: width

    Rectangle {
        anchors.centerIn: parent
        width: mark.drawn
        height: mark.drawn
        rotation: mark.kind === "diamonds" ? 45 : 0
        antialiasing: true
        radius: mark.kind === "dots" || mark.kind === "rings" ? width / 2 : mark.kind === "squares" ? 2 : 0
        color: mark.hollow ? "transparent" : mark.color
        border.width: mark.hollow ? (mark.kind === "rings" && mark.filled ? 2 : 1.2) : 0
        border.color: mark.color
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
}
