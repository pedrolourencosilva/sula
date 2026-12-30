import QtQuick
import Quickshell
import qs.common
import qs.pieces
import qs.common.state

// The name of the app under the pointer. A window of its own, like the right click menus: in the dock's, it would have the
// colours of the wallpaper (xray).
PopupWindow {
    id: names
    required property var dock
    visible: fade.value > 0.005 || clearing > 0
    color: "transparent"
    mask: Region {}   // clicks go through
    anchor.item: dock.contentItem
    // On the inner side of the dock, as long as it
    readonly property real depth: dock.upright ? 280 : 64
    readonly property rect at: dock.box(0, dock.reach, dock.windowLength, depth)
    anchor.rect { x: names.at.x; y: names.at.y + (dock.side === "bottom" ? names.depth : 0); width: 1; height: 1 }
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: (dock.side === "bottom" ? Edges.Top : Edges.Bottom) | Edges.Right
    implicitWidth: dock.upright ? depth : dock.windowLength
    implicitHeight: dock.upright ? dock.windowLength : depth

    PopupGlass {
        id: tip
        readonly property bool wanted: dock.pointed !== "" && dock.grown && !dock.menu.shown && dock.menu.waiting === null
            && !names.asking && !names.leaving && dock.dragged === ""
        property string key: ""
        readonly property real goal: dock.offset(Math.max(0, dock.keys.indexOf(key))) - dock.length / 2
        function whole(v) { return Math.round(v * names.devicePixelRatio) / names.devicePixelRatio; }   // sharp edges
        Connections {
            target: dock
            function onPointedChanged() {
                if (dock.pointed === "") return;
                names.asking = false;   // whatever became of the last press
                tip.key = dock.pointed;
                slide.snap();   // over the next icon at once
            }
        }
        QuickSpring {   // as a tooltip (TipFace)
            id: fade
            stiffness: quick ? Theme.quickStiffness : target > 0 ? Theme.openStiffness : Theme.closeStiffness
            damping: quick ? Theme.quickDamping : target > 0 ? Theme.openDamping : Theme.closeDamping
            quick: names.leaving
            target: tip.wanted ? 1 : 0
            onValueChanged: if (names.leaving && value < 0.05) names.empty()
        }
        Spring { id: slide; moves: true; target: tip.goal }   // with the dock, as it grows or shrinks
        opacity: Math.max(0, Math.min(1, fade.value))
        transformOrigin: ({ top: Item.Top, left: Item.Left, right: Item.Right })[dock.side] ?? Item.Bottom
        scale: Theme.growFrom + (1 - Theme.growFrom) * fade.still(1)   // out of the icon, as the bar's tooltips
        readonly property real across: dock.upright ? height : width
        readonly property rect at: Place.box(dock.side, dock.middle + dock.moved(slide.value * dock.squeeze) - across / 2, 4 + 4 * fade.still(1) + dock.zoom * dock.iconSize * 0.6,
            across, dock.upright ? width : height, names.width, names.height)
        x: whole(at.x)
        y: whole(at.y)
        width: Math.min(names.width - 48, Math.ceil(label.implicitWidth) + 24)
        height: 32
        screen: dock.screen
        place: Qt.point(dock.origin.x + names.at.x + x, dock.origin.y + names.at.y + y)
        Label { id: label; anchors.centerIn: parent; width: Math.min(implicitWidth, tip.width - 20); elide: Text.ElideRight; text: Dock.name(tip.key) }
    }

    // The glass of the dock's menu is a picture of the screen, and the name would be a stain in it: the name leaves in about
    // 50 ms, as the button goes down, and the menu waits for that to be drawn.
    property bool asking: false
    property bool leaving: false
    property int clearing: 0       // frames of the name's window still to draw, empty
    property var afterwards: null
    function quiet() {
        asking = true;
        if (leaving || clearing > 0) return;
        if (fade.value >= 0.05) leaving = true; else if (fade.value > 0.005) empty();
    }
    function empty() {
        leaving = false;
        fade.snap();
        clearing = 2;   // one may be on its way already
        tip.Window.window?.update();
    }
    Connections {
        target: tip.Window.window
        enabled: names.clearing > 0
        function onFrameSwapped() {
            if (--names.clearing > 0) { tip.Window.window.update(); return; }
            const job = names.afterwards;
            names.afterwards = null;
            job?.();
        }
    }
    function then(job) {   // `job` once the name is off the screen
        quiet();
        if (leaving || clearing > 0) afterwards = job;
        else job();
    }
}
