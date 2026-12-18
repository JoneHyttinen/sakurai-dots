import QtQuick

// One of the bar's three islands: a rounded, outlined container
Rectangle {
    id: island
    default property alias content: row.data
    property int padding: 14
    property alias spacing: row.spacing
    property bool highlighted: false

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Math.max(24, Theme.frame.top - 14)
    radius: Math.min(Theme.radius, height / 2)
    color: Theme.colors.surfaceContainer
    border.width: 1
    border.color: highlighted ? Qt.alpha(Theme.colors.primary, 0.6) : Theme.colors.outlineVariant
    Behavior on border.color { ColorAnimation { duration: 160 } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 18
    }
}
