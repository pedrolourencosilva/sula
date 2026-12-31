import QtQuick
import QtQuick.Layouts
import qs.common

// Part of a menu that unfolds. The layout jumps to the final size; the spring only
// moves what is drawn, in step with the glass.
Item {
    id: slot
    property bool open: false
    default property alias content: inner.data
    property real contentHeight: 0   // height of the content when open

    readonly property real shown: Math.max(0, spring.value)   // height of it now
    readonly property real offset: spring.value - spring.target   // for what is below to follow

    visible: Layout.preferredHeight > 0 || spring.value > 0.5
    Layout.fillWidth: true
    Layout.preferredHeight: open ? contentHeight : 0

    MenuSpring { id: fade; target: slot.open ? 1 : 0 }   // with Reduce motion it only fades in
    MenuSpring { id: spring; moves: true; target: slot.Layout.preferredHeight }

    Item {
        id: inner
        x: -8   // room for highlights
        width: parent.width + 16
        height: Math.max(0, spring.value)
        clip: true
        opacity: fade.veil()
    }
}
