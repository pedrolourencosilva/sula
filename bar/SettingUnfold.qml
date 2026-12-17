import QtQuick
import qs.common

// What comes out under a line or a row of blocks, growing with the spring. It takes no room, and
// holds nothing, while it is in.
Item {
    id: unfold
    required property var view
    property bool out: false
    property int lead: 0            // the space above, which comes and goes with it
    property Component content
    readonly property alias item: inside.item

    visible: height > 0.5
    height: (inside.item ? inside.item.height + lead : 0) * Math.max(0, spread.value)
    clip: true
    // Followed while it grows: by then what is above it has its place.
    onHeightChanged: if (out && inside.item) view.inSight(unfold, inside.item.height + lead)
    Spring { id: spread; target: unfold.out ? 1 : 0 }
    Loader {
        id: inside
        y: unfold.lead
        width: parent.width
        active: unfold.out || spread.value > 0.001
        sourceComponent: unfold.content
    }
}
