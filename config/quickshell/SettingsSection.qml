import QtQuick

// A group of settings: mono caption over a bordered card of rows.
// Hides itself while searching if none of its rows match.
Column {
    id: section
    property string title
    default property alias content: rows.data

    width: parent ? parent.width : 600
    spacing: 10

    Mono {
        leftPadding: 2
        text: section.title.toUpperCase()
    }

    Rectangle {
        width: parent.width
        height: rows.implicitHeight
        radius: Theme.radius + 2
        color: "transparent"
        border.width: 1
        border.color: Theme.colors.outlineVariant

        Column {
            id: rows
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
        }
    }
}
