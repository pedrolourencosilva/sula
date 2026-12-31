import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.common
import qs.common.options
import qs.pieces
import qs.common.state

// The name of the app under the pointer. A window of its own, like the right click menus: in the dock's, it would have the
// colours of the wallpaper (xray). With Options.dockPreviews its box grows, after a moment, into the windows of the app (DockPeek).
PopupWindow {
    id: names
    required property var dock
    visible: fade.value > 0.005 || clearing > 0
    color: "transparent"
    mask: Region { item: names.peeking && tip.wanted ? hold : null }   // clicks go through the name
    anchor.item: dock.contentItem
    // On the inner side of the dock, as long as it
    readonly property bool peeks: Options.dockPreviews
    readonly property real depth: !peeks ? (dock.upright ? 280 : 64)
        : Math.ceil((dock.upright ? Theme.previewWidth / 2 : Theme.previewHeight / 2 + Theme.menuRowHeight) + 4 * Theme.previewFrame + 8 + (Theme.dockZoom - 1) * Theme.dockIcon * 0.6 + 32)
    readonly property real long: peeks ? dock.screenLength : dock.windowLength
    readonly property real start: Math.round((dock.windowLength - long) / 2)
    readonly property real margin: Theme.dockFloat + (Place.upright !== dock.upright ? Place.edge(dock.screen) : 0)   // at both ends, a bar may cross there
    readonly property rect at: dock.box(start, dock.reach, long, depth)

    // The windows of the app: after as long as a tooltip waits, and over the next app at once. They stay while the pointer goes to them
    property bool peeking: false
    readonly property bool over: peeking && handler.hovered && !asking && !leaving
    onOverChanged: if (!over && peeking) linger.restart()
    onVisibleChanged: if (!visible) peeking = false
    Timer { interval: 250; running: names.peeks && !names.peeking && tip.wanted && dock.pointed !== "" && tip.many > 0; onTriggered: names.peeking = true }
    Timer { id: linger; interval: 250 }   // as the dock takes to fold
    anchor.rect { x: names.at.x; y: names.at.y + (dock.side === "bottom" ? names.depth : 0); width: 1; height: 1 }
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: (dock.side === "bottom" ? Edges.Top : Edges.Bottom) | Edges.Right
    implicitWidth: dock.upright ? depth : long
    implicitHeight: dock.upright ? long : depth

    PopupGlass {
        id: tip
        blurMax: names.peeks ? 32 : 16   // titles are read over it: as much as the dock (Underneath)
        readonly property bool wanted: dock.arrived && (dock.pointed !== "" || names.peeking && many > 0 && (handler.hovered || linger.running)) && dock.grown && !dock.menu.shown && dock.menu.waiting === null
            && !names.asking && !names.leaving && dock.dragged === ""
        property string key: ""
        readonly property int many: Dock.windows(key).length
        readonly property int index: dock.keys.indexOf(key)
        property real goal: 0
        function aim() { if (index >= 0) goal = dock.offset(index) - dock.length / 2; }   // an app that closed leaves it where it was
        onIndexChanged: aim()
        readonly property real room: dock.length
        onRoomChanged: aim()
        function whole(v) { return Math.round(v * names.devicePixelRatio) / names.devicePixelRatio; }   // sharp edges
        Connections {
            target: dock
            function onPointedChanged() {
                if (dock.pointed === "") { if (names.peeking) linger.restart(); return; }
                names.asking = false;   // whatever became of the last press
                if (names.peeks) Hyprland.refreshToplevels();   // it tells their sizes only when asked
                if (tip.key !== dock.pointed) {
                    tip.key = dock.pointed;
                    if (tip.many === 0) names.peeking = false;
                    for (const move of [unfold, wide, tall]) move.snap();
                }
                tip.aim();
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
        MenuSpring { id: unfold; moves: true; target: names.peeking ? 1 : 0 }
        MenuSpring { id: wide; moves: true; target: windows.item?.width ?? 0; onTargetChanged: if (value === 0) snap() }
        MenuSpring { id: tall; moves: true; target: windows.item?.height ?? 0; onTargetChanged: if (value === 0) snap() }
        function mix(a, b) { return a + (b - a) * Math.max(0, unfold.value); }
        readonly property real across: dock.upright ? height : width
        readonly property real along: {   // on the screen, even with many windows
            const at = dock.middle + dock.moved(slide.value * dock.squeeze) - across / 2 - names.start;
            return names.peeks ? Math.max(names.margin, Math.min(names.long - across - names.margin, at)) : at;
        }
        readonly property rect at: Place.box(dock.side, along, 4 + 4 * fade.still(1) + dock.zoom * dock.iconSize * 0.6,
            across, dock.upright ? width : height, names.width, names.height)
        x: whole(at.x)
        y: whole(at.y)
        width: Math.round(mix(Math.min(names.width - 48, Math.ceil(label.implicitWidth) + 24), wide.value))
        height: Math.round(mix(32, tall.value))
        radius: mix(12, Theme.menuRadius)
        screen: dock.screen
        place: Qt.point(dock.origin.x + names.at.x + x, dock.origin.y + names.at.y + y)
        Label { id: label; anchors.centerIn: parent; width: Math.min(implicitWidth, tip.width - 20); elide: Text.ElideRight; text: Dock.name(tip.key)
            opacity: Math.max(0, 1 - 2 * unfold.value); visible: opacity > 0 }
        Item {   // the box uncovers them, from the side of the dock
            anchors.fill: parent
            clip: true
            opacity: Math.max(0.0015, Math.min(1, 2 * unfold.value))
            Loader {
                id: windows
                active: names.peeking || unfold.value > 0.005
                x: dock.side === "right" ? parent.width - width : dock.side === "left" ? 0 : (parent.width - width) / 2
                y: dock.side === "bottom" ? parent.height - height : dock.side === "top" ? 0 : (parent.height - height) / 2
                sourceComponent: DockPeek {
                    dock: names.dock
                    app: tip.key
                    on: names.peeking && tip.wanted
                    room: names.long - 2 * names.margin
                    onPicked: names.asking = true
                }
            }
        }
    }

    Item {   // the box, and the way to it from the dock
        id: hold
        readonly property rect at: Place.box(dock.side, tip.along, 0, tip.across, dock.upright ? (dock.side === "left" ? tip.x + tip.width : names.width - tip.x) : (dock.side === "top" ? tip.y + tip.height : names.height - tip.y),
            names.width, names.height)
        x: at.x; y: at.y; width: at.width; height: at.height
        z: -1
    }
    HoverHandler { id: handler; enabled: names.peeking }   // of the whole window, but the mask leaves only that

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
