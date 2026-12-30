import QtQuick
import qs.common

// What comes out under a line, growing with the spring. It takes no room, and
// holds nothing, while it is in.
Item {
    id: unfold
    required property var view
    property bool out: false
    property int pad: Theme.settingsLinePad   // above and below; none round lines, which bring their own
    property Component content
    readonly property alias item: inside.item
    readonly property bool open: out   // for the arrows (MenuKeys)
    readonly property real contentHeight: inside.item?.height ?? 0

    visible: height > 0.5
    height: (inside.item ? inside.item.height + 2 * unfold.pad : 0) * Math.max(0, spread.value)
    clip: true
    onOutChanged: view.hold(unfold, out)
    MenuSpring { id: fade; target: unfold.out ? 1 : 0 }   // with Reduce motion it only fades in
    MenuSpring { id: spread; moves: true; target: unfold.out ? 1 : 0 }
    Loader {
        id: inside
        y: unfold.pad
        width: parent.width
        opacity: fade.veil()
        active: unfold.out || spread.value > 0.001
        sourceComponent: unfold.content
    }
}
