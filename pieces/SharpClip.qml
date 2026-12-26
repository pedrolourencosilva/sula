import QtQuick
import Quickshell.Widgets
import qs.common.state

// A ClippingRectangle that stays sharp in the settings in full screen. It is a picture of its own size, which was then
// drawn larger: here it is made as large as it is drawn, and its content is laid out as if it were not.
Item {
    id: clip
    property alias radius: shape.cornerRadius
    property alias color: shape.color
    default property alias content: inside.data

    ClippingRectangle {
        id: shape
        property real cornerRadius: 0
        width: clip.width * Settings.zoom
        height: clip.height * Settings.zoom
        scale: 1 / Settings.zoom
        transformOrigin: Item.TopLeft
        radius: cornerRadius * Settings.zoom
        Item {
            id: inside
            width: clip.width
            height: clip.height
            scale: Settings.zoom
            transformOrigin: Item.TopLeft
        }
    }
}
