import QtQuick
import Quickshell
import Quickshell.Hyprland

PopupWindow {
    id: popup
    required property Item anchorItem
    property var barWindow: null
    property int contentWidth: 280
    default property alias content: body.data
    // Floating: a separate bordered panel below the bar, instead of one
    // that slides out of the frame
    property bool floating: true
    readonly property int pad: floating ? 22 : 12
    readonly property int gap: 10  // between the bar and a floating panel

    readonly property int fillet: Theme.frame.radius  // concave corners where it meets the frame
    readonly property int corner: Theme.radius         // rounded bottom corners

    // Open/closed state; the window stays visible until the slide-out finishes
    property bool shown: false
    visible: floating ? (shown || slide.opacity > 0) : (shown || slide.y > -slide.height)

    // Horizontal centre of the icon, in bar coordinates; worked out when opening
    property real anchorX: 0

    function toggle() {
        if (!shown) {
            // Centred under the item, but kept clear of the screen's edges
            const x = anchorItem.mapToItem(null, anchorItem.width / 2, 0).x;
            const half = implicitWidth / 2;
            const margin = Theme.frame.side + 4;
            const w = barWindow ? barWindow.width : x * 2;
            anchorX = floating ? Math.max(half + Theme.frame.left, Math.min(x, w - half - margin)) : x;
        }
        shown = !shown;
    }
    function close() { shown = false }

    onShownChanged: {
        if (shown) {
            Panels.opened(popup);
            grabDelay.restart();
        } else {
            grab.active = false;
            Panels.closed(popup);
        }
    }

    // Hang from the bar's bottom edge, centred under the icon
    anchor.window: barWindow
    anchor.rect.x: anchorX
    anchor.rect.y: (barWindow ? barWindow.height : 0) + (floating ? gap : 0)
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Bottom

    implicitWidth: floating ? contentWidth + pad * 2 : contentWidth + fillet * 2
    implicitHeight: body.implicitHeight + pad * 2
    color: "transparent"

    // Close when clicking outside. The bar is included so clicking the
    // same icon again toggles the popup instead of closing and reopening it.
    HyprlandFocusGrab {
        id: grab
        windows: popup.barWindow ? [popup, popup.barWindow] : [popup]
        onCleared: popup.close()
    }
    Timer {
        id: grabDelay
        interval: 50
        onTriggered: grab.active = popup.shown
    }

    // Everything slides together; the window's top edge is the frame's
    // edge, so the popup looks like it comes out of the frame
    Item {
        id: slide
        width: parent.width
        height: parent.height
        y: popup.shown ? 0 : (popup.floating ? -10 : -height)
        opacity: popup.floating ? (popup.shown ? 1 : 0) : 1
        Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        FramePanel {
            visible: !popup.floating
            anchors.fill: parent
            edge: "top"
        }
        Rectangle {
            visible: popup.floating
            anchors.fill: parent
            radius: Theme.radius + 6
            color: Qt.alpha(Theme.colors.surface, Math.max(0.92, Config.appearance.panelOpacity))
            border.width: 1
            border.color: Theme.colors.outlineVariant
        }

        Column {
            id: body
            anchors {
                left: parent.left; leftMargin: popup.floating ? popup.pad : popup.fillet + 12
                right: parent.right; rightMargin: popup.floating ? popup.pad : popup.fillet + 12
                top: parent.top; topMargin: popup.pad
            }
            spacing: 10
        }
    }
}
