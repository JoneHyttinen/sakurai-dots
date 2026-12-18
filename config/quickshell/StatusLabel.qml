import QtQuick

// "VOL 100": a dim mono label followed by its value. As a chip (for the
// clickable ones) it gets an outline that lights up while its popup is open.
Item {
    id: sl
    property string label
    property string value
    property color valueColor: Theme.colors.text
    property bool chip: false
    property bool open: false
    property bool hovered: false

    implicitWidth: row.implicitWidth + (chip ? 22 : 0)
    implicitHeight: chip ? 24 : row.implicitHeight

    Rectangle {
        visible: sl.chip
        anchors.fill: parent
        radius: 7
        color: sl.open ? Theme.colors.surfaceContainerHigh : "transparent"
        border.width: 1
        border.color: sl.open ? Qt.alpha(Theme.colors.primary, 0.7) : sl.hovered ? Theme.colors.outline : Theme.colors.outlineVariant
        Behavior on border.color { ColorAnimation { duration: 140 } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: sl.label
            color: sl.open || sl.hovered ? Theme.colors.subtext : Theme.colors.outline
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.small
            font.letterSpacing: 1
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: sl.value
            color: sl.valueColor
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSize.small
            font.weight: Font.Medium
            font.letterSpacing: 0.5
        }
    }
}
