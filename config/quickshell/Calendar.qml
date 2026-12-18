import QtQuick

// Month grid in mono: weekday heads, this month's days, today on an accent
// tile, days already gone dimmed. Scroll to change month; the arrows live
// with the clock (shiftMonth / isCurrent).
Column {
    id: cal
    property date today: new Date()
    property date shown: new Date()  // the month on display
    readonly property bool isCurrent: shown.getFullYear() === today.getFullYear() && shown.getMonth() === today.getMonth()
    readonly property bool isPast: shown.getFullYear() * 12 + shown.getMonth() < today.getFullYear() * 12 + today.getMonth()
    readonly property int offset: (new Date(shown.getFullYear(), shown.getMonth(), 1).getDay() + 6) % 7  // Monday = 0
    readonly property int daysInMonth: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
    readonly property real cellWidth: width / 7

    spacing: 2

    function shiftMonth(n) {
        shown = new Date(shown.getFullYear(), shown.getMonth() + n, 1);
    }
    function reset() {
        shown = today;
    }

    // Weekday heads
    Row {
        Repeater {
            model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
            delegate: Text {
                required property string modelData
                width: cal.cellWidth
                height: 26
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: modelData
                color: Theme.colors.outline
                font.family: Theme.monoFont
                font.pixelSize: Theme.fontSize.tiny
                font.letterSpacing: 1
            }
        }
    }

    // Always six rows, so the card doesn't jump between months
    Grid {
        columns: 7

        Repeater {
            model: 42
            delegate: Item {
                required property int index
                readonly property int day: index - cal.offset + 1
                readonly property bool inMonth: day >= 1 && day <= cal.daysInMonth
                readonly property bool isToday: cal.isCurrent && day === cal.today.getDate()
                readonly property bool gone: cal.isPast || (cal.isCurrent && day < cal.today.getDate())

                width: cal.cellWidth
                height: 28

                Rectangle {
                    visible: parent.isToday
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 2, 40)
                    height: 28
                    radius: 8
                    color: Theme.colors.primary
                }
                Text {
                    visible: parent.inMonth
                    anchors.centerIn: parent
                    text: parent.day
                    color: parent.isToday ? Theme.colors.primaryText : parent.gone ? Theme.colors.outline : Theme.colors.text
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.fontSize.small
                    font.weight: parent.isToday ? Font.Bold : Font.Normal
                }
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => cal.shiftMonth(event.angleDelta.y > 0 ? -1 : 1)
    }
}
