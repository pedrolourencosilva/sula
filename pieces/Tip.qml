import QtQuick
import Quickshell
import qs.common

// The label of something under the pointer: it comes out of it after a moment (at once after another one: Tips), and goes back into it. Only for what is not
// on the screen already; a name counts when the symbol is not enough to tell: an app, a tool.
Scope {
    id: tip
    required property Item item
    property string text: ""
    property int count: -1           // the number in it that turns as it changes (Counted)
    property string side: Place.bar  // of the screen the item is at: the label is on the other side of it
    readonly property bool upright: Place.isUpright(side)
    property int gap: 6             // from the item
    property string told: ""         // the last text: it is what goes away when there is none any more
    property bool following: false   // right after another one: it comes out nearly at once
    onTextChanged: if (text !== "") told = text; else hover(false)

    function hover(on) {
        if (on && text !== "") {
            if (loader.leaving) return;
            if (loader.active && !loader.empty) { loader.wanted = true; Tips.came(tip); }   // still going: it turns back
            else {
                following = Tips.warm();
                if (following) { delay.stop(); show(); } else delay.restart();
            }
        }
        else { delay.stop(); loader.wanted = false; Tips.went(tip); }
    }
    function show() { loader.empty = loader.leaving = false; loader.wanted = true; loader.active = true; Tips.came(tip); }
    Component.onDestruction: Tips.went(tip)
    // Pressed. The glass of a menu takes a picture of the screen as it is made: the label has to be off it first. Hyprland
    // fades a closed popup out for longer than a click may wait, so it leaves in about 50 ms, is emptied, and closed once that is drawn: then `job`.
    property var jobs: []
    function press(job) {
        delay.stop();
        Tips.forget();
        if (!loader.active) { job?.(); return; }
        jobs = job ? [job] : [];
        if (loader.leaving) return;
        loader.leaving = true;
        if (loader.item) loader.item.check(); else empty();
    }
    function empty() { loader.empty = true; cleared.restart(); }
    function then(job) {   // the click: after what `press` still waits for
        hover(false);
        if (loader.leaving) jobs = [...jobs, job]; else job();
    }
    function drop() { jobs = []; if (!loader.leaving) loader.active = false; }   // let go elsewhere
    Timer {
        id: cleared
        interval: 40
        onTriggered: { loader.active = loader.leaving = false; const now = tip.jobs; tip.jobs = []; for (const job of now) job(); }
    }
    Timer { id: delay; interval: 500; onTriggered: tip.show() }

    function putAway() { if (!loader.wanted && !loader.leaving) loader.active = false; }
    LazyLoader {
        id: loader
        property bool empty: false
        property bool leaving: false   // pressed: `cleared` closes it
        property bool wanted: false   // false: it goes back into the item, and is closed there
        PopupWindow {
            visible: true
            color: "transparent"
            function check() { if (loader.leaving && !loader.empty && out.value < 0.05) tip.empty(); }
            anchor.item: tip.item
            readonly property int inwards: ({ bottom: Edges.Top, left: Edges.Right, right: Edges.Left })[tip.side] ?? Edges.Bottom
            anchor.edges: inwards
            anchor.gravity: inwards
            // As wide as it may get: the box changes inside it
            implicitWidth: Math.ceil(Math.max(box.width, widest.advanceWidth + 20)) + (tip.upright ? tip.gap : 0)
            implicitHeight: box.height + (tip.upright ? 0 : tip.gap)
            TextMetrics { id: widest; font: words.font; text: tip.count < 0 ? "" : tip.told.replace(String(tip.count), "100") }
            QuickSpring {
                id: out
                stiffness: quick ? Theme.quickStiffness : target > 0 ? Theme.openStiffness : Theme.closeStiffness
                damping: quick ? Theme.quickDamping : target > 0 ? Theme.openDamping : Theme.closeDamping
                quick: loader.leaving || tip.following && loader.wanted || !loader.wanted && Tips.shown !== null   // and it makes way for the next as fast
                property bool begun: false   // a spring is made where its target is: this one has to come out
                target: begun && loader.wanted && !loader.leaving && (box.ready || late.done) ? 1 : 0
                onValueChanged: check()
                onRunningChanged: if (!running) Qt.callLater(tip.putAway)
            }
            Component.onCompleted: Qt.callLater(() => out.begun = true)
            Timer { id: late; property bool done: false; interval: 120; running: true; onTriggered: done = true }   // no picture came
            Connections {   // it was let go before it had begun to come out
                target: loader
                function onWantedChanged() { if (!out.running && out.value === 0) Qt.callLater(tip.putAway); }
            }

            ClickGuard {}
            PopupGlass {
                id: box
                visible: !loader.empty
                readonly property rect spot: Place.box(tip.side, ((tip.upright ? parent.height : parent.width) - (tip.upright ? height : width)) / 2, tip.gap,
                    tip.upright ? height : width, tip.upright ? width : height, parent.width, parent.height)
                x: spot.x
                y: spot.y
                opacity: Math.max(0, Math.min(1, out.value))
                transformOrigin: ({ bottom: Item.Bottom, left: Item.Left, right: Item.Right })[tip.side] ?? Item.Top
                scale: Theme.growFrom + (1 - Theme.growFrom) * out.still(1)   // as the right click menus
                width: words.implicitWidth + 20
                height: words.implicitHeight + 12
                radius: 9
                tint: BarTone.panel
                // Its window is along the edge of `side`, or the whole screen: from where the item is in it, where it is on the screen
                screen: tip.item.QsWindow.window?.screen ?? null
                place: {
                    const at = tip.item.mapToItem(null, tip.item.width / 2, tip.item.height / 2), window = tip.item.QsWindow.window;
                    if (!window || !screen) return Qt.point(-1, -1);
                    const along = Place.alongOf(tip.side, at.x, at.y) - (tip.upright ? height : width) / 2;
                    const spot = Place.box(tip.side, along, Place.awayOf(tip.side, at.x, at.y, window.width, window.height) + (tip.upright ? tip.item.width : tip.item.height) / 2 + tip.gap,
                        tip.upright ? height : width, tip.upright ? width : height, screen.width, screen.height);
                    return Qt.point(spot.x, spot.y);
                }
                Counted { id: words; anchors.centerIn: parent; text: tip.told; count: tip.count }
            }
        }
    }
}
