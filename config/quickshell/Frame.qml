import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

Scope {
    id: root
    required property var modelData

    // Invisible, click-through strips that reserve space along an edge
    component EdgeZone: PanelWindow {
        screen: root.modelData
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "qs-frame-zone"
    }

    EdgeZone {
        anchors {
            left: true
            top: true
            bottom: true
        }
        implicitWidth: Theme.frame.left
        exclusiveZone: Theme.frame.left
    }
    EdgeZone {
        anchors {
            right: true
            top: true
            bottom: true
        }
        implicitWidth: Theme.frame.side
        exclusiveZone: Theme.frame.side
    }
    EdgeZone {
        anchors {
            left: true
            right: true
            bottom: true
        }
        implicitHeight: Theme.frame.side
        exclusiveZone: Theme.frame.side
    }

    // The visible frame
    PanelWindow {
        screen: root.modelData
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}  // clicks pass straight through
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "qs-frame"

        Shape {
            id: shape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Qt.alpha(Theme.colors.surface, Config.appearance.panelOpacity)
                strokeColor: "transparent"
                fillRule: ShapePath.OddEvenFill  // inner rectangle becomes a hole

                PathRectangle {
                    x: 0
                    y: 0
                    width: shape.width
                    height: shape.height
                }
                PathRectangle {
                    x: Theme.frame.left
                    y: Theme.frame.top
                    width: shape.width - Theme.frame.left - Theme.frame.side
                    height: shape.height - Theme.frame.top - Theme.frame.side
                    radius: Theme.frame.radius
                }
            }
        }

        // Corner marks: a thin L in each corner of the wallpaper, like crop
        // marks. Under the windows, so they show on empty workspaces.
        Repeater {
            model: Config.appearance.cornerMarks ? [[0, 0], [1, 0], [0, 1], [1, 1]] : []
            delegate: Item {
                id: mark
                required property var modelData
                readonly property bool atRight: modelData[0] === 1
                readonly property bool atBottom: modelData[1] === 1
                readonly property int inset: Math.round(Theme.frame.radius * 0.45) + 6
                readonly property int arm: 14
                readonly property real weight: 1.5
                readonly property color ink: Qt.alpha(Theme.colors.text, 0.55)

                width: arm
                height: arm
                x: atRight ? shape.width - Theme.frame.side - inset - arm : Theme.frame.left + inset
                y: atBottom ? shape.height - Theme.frame.side - inset - arm : Theme.frame.top + inset

                Rectangle {
                    width: parent.width
                    height: mark.weight
                    y: mark.atBottom ? parent.height - height : 0
                    color: mark.ink
                }
                Rectangle {
                    width: mark.weight
                    height: parent.height
                    x: mark.atRight ? parent.width - width : 0
                    color: mark.ink
                }
            }
        }
    }
}
