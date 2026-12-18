import QtQuick
import QtQuick.Layouts

// The dashboard: a floating, bordered panel under the clock with four tabs.
// Each page can put something on the right of the tab bar (headerRight).
BarPopup {
    id: dash
    property var wallpaperPicker: null
    property int tab: 0

    floating: true
    contentWidth: 956

    readonly property var tabs: ["Overview", "Media", "System", "Notifications"]

    // Open (if needed) on a tab, by name
    function show(name) {
        const i = tabs.findIndex(t => t.toLowerCase() === String(name).toLowerCase());
        if (i >= 0)
            tab = i;
        if (!shown)
            toggle();
    }

    // Slide the new page in from the side you're moving towards
    property int lastTab: 0
    onTabChanged: {
        pageSlide.from = tab > lastTab ? 28 : -28;
        lastTab = tab;
        pageAnim.restart();
    }

    ParallelAnimation {
        id: pageAnim
        NumberAnimation {
            id: pageSlide
            target: pageShift
            property: "x"
            to: 0
            duration: 280
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: pages
            property: "opacity"
            from: 0
            to: 1
            duration: 220
        }
    }

    // ── Tab bar ──────────────────────────────────────────
    Item {
        width: parent.width
        height: 44

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Repeater {
                model: dash.tabs
                delegate: MouseArea {
                    id: tb
                    required property string modelData
                    required property int index
                    readonly property bool active: dash.tab === index

                    width: tabRow.implicitWidth + 44
                    height: 36
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dash.tab = index

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.colors.surfaceContainer
                        opacity: tb.active ? 1 : tb.containsMouse ? 0.5 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }
                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 10

                        Rectangle {
                            visible: tb.active
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            rotation: 45
                            antialiasing: true
                            color: Theme.colors.primary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tb.modelData.toUpperCase()
                            color: tb.active ? Theme.colors.text : tb.containsMouse ? Theme.colors.subtext : Theme.colors.outline
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSize.small
                            font.weight: tb.active ? Font.Medium : Font.Normal
                            font.letterSpacing: 3
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }
                }
            }
        }

        // The current page's header extras
        Loader {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            sourceComponent: pages.children[dash.tab]?.headerRight ?? null
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.colors.outlineVariant
    }

    Item {
        width: 1
        height: 6
    }

    // ── Pages; the dashboard takes the height of the current one ──
    StackLayout {
        id: pages
        width: parent.width
        height: children[currentIndex]?.implicitHeight ?? 0
        currentIndex: dash.tab
        clip: true // while the height animates, the new page doesn't spill over

        Behavior on height {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }

        transform: Translate {
            id: pageShift
        }

        OverviewPage {
            active: dash.shown && dash.tab === 0
            dashboard: dash
            wallpaperPicker: dash.wallpaperPicker
            targetScreen: dash.barWindow?.screen ?? null
        }

        MediaPage {
            active: dash.shown && dash.tab === 1
            dashboard: dash
        }

        SystemPage {
            active: dash.shown && dash.tab === 2
        }

        NotificationsPage {
            active: dash.shown && dash.tab === 3
            dashboard: dash
        }
    }
}
