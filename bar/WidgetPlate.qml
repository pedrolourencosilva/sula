import QtQuick
import qs.common

// A widget alone on its plate, with room around it for the shadow: in "Edit bar & widgets" and its piles.
// On the desktop, WidgetWindow.
Item {
    id: plate
    required property var widget
    required property var screen
    required property rect place     // on its screen
    required property date now
    property bool joined: false
    property real glazed: 1          // joined, the plate under it is another
    readonly property alias pad: glass.pad

    width: glass.width
    height: glass.height

    WidgetGlass { id: glass; screen: plate.screen; place: plate.place; opacity: plate.glazed; visible: opacity > 0 }
    WidgetFace {
        x: plate.pad
        y: plate.pad
        width: plate.place.width
        height: plate.place.height
        widget: plate.widget
        now: plate.now
        covered: false
        joined: plate.joined
    }
}
