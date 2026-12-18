import QtQuick

// A bordered dashboard card. Optional mono caption on the left and a
// trailing note on the right of its header; content goes below.
Rectangle {
    id: card
    property string caption: ""
    property string trailing: ""
    property int padding: 18
    property alias spacing: body.spacing
    default property alias content: body.data

    implicitHeight: body.implicitHeight + padding * 2
    radius: Theme.radius + 2
    color: "transparent"
    border.width: 1
    border.color: Theme.colors.outlineVariant

    Column {
        id: body
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: card.padding
        }
        spacing: 12

        Item {
            visible: card.caption !== "" || card.trailing !== ""
            width: parent.width
            height: 16

            Mono {
                anchors.verticalCenter: parent.verticalCenter
                text: card.caption
            }
            Mono {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                text: card.trailing
            }
        }
    }
}
