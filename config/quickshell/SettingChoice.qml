import QtQuick

// Segmented control: mono options in an outlined pill, the chosen one filled
Rectangle {
    id: choice
    property var options: []   // [{ value, label }]
    property var current
    signal chosen(var value)

    implicitWidth: row.implicitWidth + 8
    implicitHeight: 38
    radius: 11
    color: "transparent"
    border.width: 1
    border.color: Theme.colors.outlineVariant

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2

        Repeater {
            model: choice.options
            delegate: MouseArea {
                id: opt
                required property var modelData
                readonly property bool active: modelData.value === choice.current

                width: optLabel.implicitWidth + 28
                height: 30
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: choice.chosen(modelData.value)

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: opt.active ? Theme.colors.primary : Theme.colors.surfaceContainer
                    opacity: opt.active ? 1 : opt.containsMouse ? 1 : 0
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                Text {
                    id: optLabel
                    anchors.centerIn: parent
                    text: String(opt.modelData.label).toUpperCase()
                    color: opt.active ? Theme.colors.primaryText : opt.containsMouse ? Theme.colors.text : Theme.colors.subtext
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.tiny
                    font.weight: opt.active ? Font.Bold : Font.Medium
                    font.letterSpacing: 2
                }
            }
        }
    }
}
