import QtQuick

// "VOL 100": a dim mono label followed by its value
Row {
    property string label
    property string value
    property color valueColor: Theme.colors.text

    spacing: 6

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.label
        color: Theme.colors.outline
        font.family: Theme.monoFont
        font.pixelSize: Theme.fontSize.small
        font.letterSpacing: 1
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.value
        color: parent.valueColor
        font.family: Theme.monoFont
        font.pixelSize: Theme.fontSize.small
        font.weight: Font.Medium
        font.letterSpacing: 0.5
    }
}
