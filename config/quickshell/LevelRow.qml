import QtQuick

// "VOL ──■── 72": mono label, slider, value. Click the label to mute.
Item {
    id: lvl
    property string label
    property real value: 0
    property bool muted: false
    property bool mutable: true
    signal moved(real v)
    signal toggled

    implicitHeight: 26

    MouseArea {
        id: labelArea
        anchors.verticalCenter: parent.verticalCenter
        width: 48
        height: parent.height
        enabled: lvl.mutable
        hoverEnabled: true
        cursorShape: lvl.mutable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: lvl.toggled()

        Mono {
            anchors.verticalCenter: parent.verticalCenter
            text: lvl.muted ? "OFF" : lvl.label
            color: lvl.muted ? Theme.colors.error : labelArea.containsMouse ? Theme.colors.text : Theme.colors.outline
        }
    }
    SliderBar {
        anchors {
            left: labelArea.right
            right: valueText.left
            rightMargin: 16
            verticalCenter: parent.verticalCenter
        }
        value: lvl.value
        opacity: lvl.muted ? 0.4 : 1
        onMoved: v => lvl.moved(v)
    }
    Text {
        id: valueText
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        width: 30
        horizontalAlignment: Text.AlignRight
        text: Math.round(lvl.value * 100)
        color: Theme.colors.text
        font.family: Theme.monoFont
        font.pixelSize: Theme.fontSize.small
    }
}
