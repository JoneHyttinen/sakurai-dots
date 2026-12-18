import QtQuick

// A dashboard toggle card: mono caption over a label, with a diamond on the
// right that's outlined when off and filled when on.
MouseArea {
    id: tile
    property string caption
    property string label
    property bool active: false

    implicitHeight: 56
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: tile.active ? Theme.colors.surfaceContainer : tile.containsMouse ? Qt.alpha(Theme.colors.surfaceContainer, 0.5) : "transparent"
        border.width: 1
        border.color: tile.active ? Qt.alpha(Theme.colors.primary, 0.75) : tile.containsMouse ? Theme.colors.outline : Theme.colors.outlineVariant
        scale: tile.pressed ? 0.98 : 1
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }
        Behavior on scale { NumberAnimation { duration: 100 } }
    }

    Column {
        anchors {
            left: parent.left
            leftMargin: 13
            right: diamond.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 3

        Mono {
            text: tile.caption.toUpperCase()
            color: tile.active ? Theme.colors.subtext : Theme.colors.outline
        }
        Text {
            width: parent.width
            text: tile.label
            elide: Text.ElideRight
            color: Theme.colors.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize.medium
        }
    }

    Rectangle {
        id: diamond
        anchors {
            right: parent.right
            rightMargin: 15
            verticalCenter: parent.verticalCenter
        }
        width: 8
        height: 8
        rotation: 45
        antialiasing: true
        color: tile.active ? Theme.colors.primary : "transparent"
        border.width: tile.active ? 0 : 1
        border.color: Theme.colors.outline
    }
}
