import QtQuick
import Quickshell
import qs.common

// The label of something under the pointer: it comes out of it after a moment (at once after another one: Tips), and goes back into it. Only for what is not
// on the screen already; a name counts when the symbol is not enough to tell: an app, a tool.
Scope {
    id: tip
    required property Item item
    property string text: ""
    property int count: -1           // the number in it, if it may change while it is out: room is left for 100
    property string side: Place.bar  // of the screen the item is at: the label is on the other side of it
    readonly property bool upright: Place.isUpright(side)
    property int gap: 6             // from the item
    property string told: ""         // the last text: it is what goes away when there is none any more
    property bool following: false   // right after another one: it is there at once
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
    function show() { loader.empty = loader.leaving = false; loader.wanted = true; Tips.came(tip); loader.active = true; }   // in this order: its window takes it from there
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
        if (loader.item && face) face.check(); else empty();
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
    Timer { id: delay; interval: 250; onTriggered: tip.show() }

    function putAway() { if (!loader.wanted && !loader.leaving) loader.active = false; }
    LazyLoader {
        id: loader
        property bool empty: false
        property bool leaving: false   // pressed: `cleared` closes it
        property bool wanted: false   // false: it goes back into the item, and is closed there
        // A layer, as the menus: Hyprland fades every popup in and out by itself, over our own motion, and no rule of ours stops that. Its
        // place is worked out here, which takes knowing where the item's window is: beside one that floats, it is a popup.
        source: Qt.resolvedUrl(tip.floats ? "TipPopup.qml" : "TipLayer.qml")   // by name: the tests have no layers
    }
    readonly property var host: item.QsWindow.window
    readonly property bool floats: (host?.margins ?? null) === null || (host?.anchors ?? null) === null
    Connections {
        target: Tips
        function onTaken(by) { if (by !== tip && loader.active && !loader.leaving) { loader.wanted = false; loader.active = false; } }
    }

    // Where a window of this size goes on the screen: past the item, in the middle of it, and never out of the screen
    function placeOf(width, height) {
        const w = host.width, h = host.height, screen = host.screen, a = host.anchors, m = host.margins;
        const at = item.mapToItem(null, 0, 0);
        // The bar goes from one end to the other, but for a dock that makes room at one of them
        const beside = a.left && a.right && Place.dock === "left" ? screen.width - w - m.left - m.right : 0;
        const under = a.top && a.bottom && Place.dock === "top" ? screen.height - h - m.top - m.bottom : 0;
        const x = at.x + beside + (a.left ? m.left : a.right ? screen.width - m.right - w : (screen.width - w) / 2);
        const y = at.y + under + (a.top ? m.top : a.bottom ? screen.height - m.bottom - h : (screen.height - h) / 2);
        const left = side === "left" ? x + item.width : side === "right" ? x - width : x + (item.width - width) / 2;
        const top = side === "top" ? y + item.height : side === "bottom" ? y - height : y + (item.height - height) / 2;
        return Qt.point(Math.round(Math.max(0, Math.min(screen.width - width, left))), Math.round(Math.max(0, Math.min(screen.height - height, top))));
    }

    property var face: null   // the TipFace that is out
    property alias loader: loader
}
