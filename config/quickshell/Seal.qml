import QtQuick

// The hanko: Config.appearance.sealText in a tilted, outlined square.
// Two characters stack in one column; up to four go in two columns,
// read right to left like a real seal.
Rectangle {
    id: seal
    property int size: 28
    property bool hovered: false
    readonly property var chars: Array.from(Config.appearance.sealText).slice(0, 4)
    readonly property int perColumn: chars.length <= 2 ? chars.length : Math.ceil(chars.length / 2)

    width: size
    height: size
    rotation: -4
    antialiasing: true
    radius: Math.round(size * 0.22)
    color: Qt.alpha(Theme.colors.primary, hovered ? 0.16 : 0.06)
    border.width: 1.2
    border.color: Theme.colors.primary

    Row {
        anchors.centerIn: parent
        layoutDirection: Qt.RightToLeft

        Repeater {
            model: Math.ceil(seal.chars.length / Math.max(1, seal.perColumn))
            delegate: Text {
                required property int index
                text: seal.chars.slice(index * seal.perColumn, (index + 1) * seal.perColumn).join("\n")
                color: Theme.colors.primary
                font.family: Theme.sealFont
                font.weight: Font.Bold
                font.pixelSize: Math.round(seal.size * (seal.chars.length <= 1 ? 0.54 : seal.chars.length <= 2 ? 0.36 : 0.32))
                lineHeight: 0.92
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
