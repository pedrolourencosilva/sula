import QtQuick
import qs.common

// What a tooltip (Tip) draws in its window: the glass, the text, and how it comes and goes.
Item {
    id: face
    required property var tip      // the Tip it is of
    readonly property var loader: tip.loader
    property point on: Qt.point(-1, -1)   // the screen, where it is
    // As wide as it may get: the box changes inside it
    implicitWidth: Math.ceil(Math.max(box.width, widest.advanceWidth + 20)) + (tip.upright ? tip.gap : 0)
    implicitHeight: box.height + (tip.upright ? 0 : tip.gap)
    function check() { if (loader.leaving && !loader.empty && out.value < 0.05) tip.empty(); }
    TextMetrics { id: widest; font: words.font; text: tip.count < 0 ? "" : tip.told.replace(String(tip.count), "100") }
    QuickSpring {
        id: out
        stiffness: quick ? Theme.quickStiffness : target > 0 ? Theme.openStiffness : Theme.closeStiffness
        damping: quick ? Theme.quickDamping : target > 0 ? Theme.openDamping : Theme.closeDamping
        quick: loader.leaving
        atOnce: tip.following && loader.wanted
        property bool begun: false   // a spring is made where its target is: this one has to come out
        target: begun && loader.wanted && !loader.leaving && (box.ready || late.done) ? 1 : 0
        onValueChanged: face.check()
        onRunningChanged: if (!running) Qt.callLater(tip.putAway)
    }
    Component.onCompleted: { tip.face = face; Qt.callLater(() => out.begun = true); }
    Timer { id: late; property bool done: false; interval: 120; running: true; onTriggered: done = true }   // no picture came
    Connections {   // it was let go before it had begun to come out
        target: loader
        function onWantedChanged() { if (!out.running && out.value === 0) Qt.callLater(tip.putAway); }
    }

    ClickGuard {}
    PopupGlass {
        id: box
        visible: !loader.empty
        readonly property rect spot: Place.box(tip.side, ((tip.upright ? face.height : face.width) - (tip.upright ? height : width)) / 2, tip.gap,
            tip.upright ? height : width, tip.upright ? width : height, face.width, face.height)
        x: spot.x
        y: spot.y
        opacity: Math.max(0, Math.min(1, out.value))
        transformOrigin: ({ bottom: Item.Bottom, left: Item.Left, right: Item.Right })[tip.side] ?? Item.Top
        scale: Theme.growFrom + (1 - Theme.growFrom) * out.still(1)   // as the right click menus
        width: words.implicitWidth + 20
        height: words.implicitHeight + 12
        radius: 9
        tint: BarTone.panel
        screen: tip.host?.screen ?? null
        place: face.on.x < 0 ? face.on : Qt.point(face.on.x + x, face.on.y + y)
        Counted { id: words; anchors.centerIn: parent; text: tip.told; count: tip.count }
    }
}
