import QtQuick

// One setting: label and description on the left, its control on the right.
// Rows after the first get a hairline above them. flash() highlights the
// row briefly (used when jumping here from search).
Item {
    id: row
    readonly property bool isSettingRow: true  // found by the settings search
    property string label
    property string description: ""
    default property alias control: slot.data

    function flash() {
        flashAnim.restart();
    }

    // Wide controls (long segmented choices) go under the text instead
    readonly property bool stacked: slot.width > width * 0.68

    width: parent ? parent.width : 600
    implicitHeight: stacked ? textCol.implicitHeight + slot.height + 44 : Math.max(textCol.implicitHeight, slot.height) + 30

    Rectangle {
        id: hl
        anchors {
            fill: parent
            margins: 1
        }
        radius: Theme.radius
        color: Theme.colors.primary
        opacity: 0
        SequentialAnimation {
            id: flashAnim
            NumberAnimation { target: hl; property: "opacity"; to: 0.14; duration: 160 }
            PauseAnimation { duration: 500 }
            NumberAnimation { target: hl; property: "opacity"; to: 0; duration: 600 }
        }
    }

    Rectangle {
        visible: row.y > 0
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        height: 1
        color: Theme.colors.outlineVariant
    }

    Column {
        id: textCol
        anchors {
            left: parent.left
            leftMargin: 20
            right: row.stacked ? parent.right : slot.left
            rightMargin: 20
        }
        y: row.stacked ? 15 : (row.height - height) / 2
        spacing: 3

        Text {
            width: parent.width
            text: row.label
            color: Theme.colors.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize.medium
            font.weight: Font.Medium
        }
        Text {
            visible: text !== ""
            width: parent.width
            text: row.description
            wrapMode: Text.Wrap
            color: Theme.colors.subtext
            font.family: Theme.font
            font.pixelSize: Theme.fontSize.small
        }
    }

    Item {
        id: slot
        x: row.stacked ? 20 : row.width - width - 20
        y: row.stacked ? textCol.y + textCol.implicitHeight + 14 : (row.height - height) / 2
        width: childrenRect.width
        height: childrenRect.height
    }
}
