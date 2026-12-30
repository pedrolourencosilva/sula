import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.state
import qs.modules.menus

// What draws a pinned screenshot on one screen. Hyprland gives a window its new size a frame before or after its new picture, so an image
// that grew with its window would shake. Two windows take turns instead: one shows the image and has room round it to grow in, with nothing
// changing but the image; for another room, or to be carried, the other one is made ready, unseen, and takes its place. Carried, the window goes with
// the image, all of a piece, while the one that was pressed stays where it was: the pointer is counted from it. At rest there is only one, as large as the image.
Scope {
    id: stage
    required property var screen
    required property var pin
    readonly property bool home: pin.home === screen.name
    readonly property int room: Theme.menuShadowReach + Theme.menuShadowDrop   // for the shadow
    readonly property rect image: Qt.rect(pin.x - screen.x, pin.y - screen.y, pin.width, pin.height)

    function around(r, more = 0) {   // whole points, and more room to grow in
        const w = room + r.width * more, h = room + r.height * more;
        const x = Math.floor(r.x - w), y = Math.floor(r.y - h);
        return Qt.rect(x, y, Math.ceil(r.x + r.width + w) - x, Math.ceil(r.y + r.height + h) - y);
    }
    function local(r) { return Qt.rect(r.x - screen.x, r.y - screen.y, r.width, r.height); }
    function both(a, b) {
        const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y);
        return Qt.rect(x, y, Math.max(a.x + a.width, b.x + b.width) - x, Math.max(a.y + a.height, b.y + b.height) - y);
    }
    function holds(a, b) { return a.x <= b.x && a.y <= b.y && a.x + a.width >= b.x + b.width && a.y + a.height >= b.y + b.height; }

    property int front: 0
    readonly property var shown: front === 0 ? one : two
    readonly property var spare: front === 0 ? two : one
    property var after: null
    property bool turning: false
    // The other window takes over, with this room, and `job` runs then
    function turn(frame, rides, job) {
        after = job ?? null;
        spare.frame = frame;
        spare.rides = rides;
        spare.frames = 0;
        spare.active = true;
        turning = true;
        spare.item?.ask();
    }
    function turned() {
        const last = shown;
        turning = false;
        last.lingers = true;   // until the new one is on the screen for sure
        front = 1 - front;
        const job = after;
        after = null;
        job?.();
    }

    readonly property bool hovered: one.over || two.over
    readonly property bool awake: hovered || pin.moving || menu.open
    readonly property real growth: 0.3   // how much more room there is while it is used, at each side
    Timer {   // and with the pointer gone, as little as it can hold
        interval: 600
        running: stage.home && pin.born && !stage.awake && !stage.turning && (stage.spare.active || !stage.tight)
        onTriggered: {
            if (stage.tight) { stage.spare.active = false; return; }
            stage.turn(stage.around(stage.local(pin.goal)), false);
        }
    }
    readonly property bool tight: {
        const a = shown.frame, b = around(local(pin.goal));
        return !shown.rides && a.width <= b.width + 1 && a.height <= b.height + 1;
    }

    // The wheel. The keys go to the window that has the keyboard, never this one: whether Ctrl is down is asked of Hyprland (4 ms), at
    // the first turn and again with those that came meanwhile
    property real turns: 0
    property point spot
    function roll(delta, at) {
        turns += delta;
        spot = at;
        if (!ctrl.running) ctrl.running = true;
    }
    Process {
        id: ctrl
        command: ["hyprctl", "eval", 'error(tostring(hl.is_key_down("Control_L") or hl.is_key_down("Control_R")))']
        stdout: StdioCollector { id: said }
        onExited: {
            const by = stage.turns;
            stage.turns = 0;
            if (/: true\s*$/.test(said.text)) pin.clarity = Math.max(0.2, Math.min(1, pin.clarity + by / 1200));
            else stage.wheel(by);
        }
    }
    // What comes while the other window is made ready is added up
    property real wanted: 0
    function wheel(delta) {
        if (pin.dragging || pin.leaving || !pin.born) return;
        wanted = Math.max(pin.least, Math.min(pin.most, (wanted || pin.goalSize) * Math.pow(1.1, delta / 120)));
        grow();
    }
    function grow() {
        if (wanted === 0) return;
        const to = pin.sized(wanted, spot), needs = around(both(image, local(to)));
        if (turning) { after = grow; return; }
        shown.still();
        if (!holds(shown.frame, needs)) { turn(both(needs, around(local(to), growth)), false, grow); return; }
        wanted = 0;
        pin.zooming = true;
        pin.go(to);
    }

    // The hand
    property var hold: null    // where on the image, and the window it was pressed in
    function take(plane, at) {   // the last window to come is over the others: what is pressed comes to the front, and not what is only pointed at
        hold = { plane: plane, x: at.x - pin.x, y: at.y - pin.y, from: at };
        wanted = 0;
        turn(around(image, growth), true);
    }
    function carry(at) {
        if (!hold) return;
        if (!pin.dragging) {
            if (Math.hypot(at.x - hold.from.x, at.y - hold.from.y) < 4) return;
            pin.zooming = false;
            pin.dragging = true;
            hold = { plane: hold.plane, x: at.x - pin.x, y: at.y - pin.y, from: at };
        }
        pin.put(Math.round(at.x - hold.x), Math.round(at.y - hold.y));
    }
    function letGo(at) {
        hold = null;
        if (!pin.dragging) return;
        const under = Quickshell.screens.find(s => at.x >= s.x && at.x < s.x + s.width && at.y >= s.y && at.y < s.y + s.height);
        if (under) pin.home = under.name;
        pin.dragging = false;
        pin.stay();
    }

    Component.onCompleted: {
        if (pin.born) { one.frame = around(image, growth); one.rides = true; }   // it comes from another screen
        else one.frame = around(both(local(pin.first), local(pin.landing)));
        one.active = true;
    }

    Plane { id: one; index: 0 }
    Plane { id: two; index: 1 }

    component Plane: LazyLoader {
        id: plane
        required property int index
        property rect frame: Qt.rect(0, 0, 1, 1)
        property bool rides: false      // the window goes with the image
        property bool lingers: false
        property int frames: 0          // drawn since it was last changed
        readonly property bool first: stage.front === index
        readonly property bool over: item?.over ?? false
        readonly property point lead: rides ? Qt.point(Math.round((frame.width - pin.width) / 2), Math.round((frame.height - pin.height) / 2)) : Qt.point(0, 0)
        readonly property point corner: rides ? Qt.point(Math.round(stage.image.x) - lead.x, Math.round(stage.image.y) - lead.y) : Qt.point(frame.x, frame.y)
        function still() { if (rides) { frame = Qt.rect(corner.x, corner.y, frame.width, frame.height); rides = false; } }   // it stays where it is
        active: false
        onActiveChanged: { frames = 0; lingers = false; }

        PanelWindow {
            id: win
            readonly property bool over: mouse.containsMouse || cross.containsMouse
            readonly property point place: Qt.point(stage.image.x - plane.corner.x, stage.image.y - plane.corner.y)
            function ask() { contents.Window.window?.update(); }
            screen: stage.screen
            color: "transparent"
            anchors { top: true; left: true }
            margins { left: plane.corner.x; top: plane.corner.y }
            implicitWidth: plane.frame.width
            implicitHeight: plane.frame.height
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shot-pin"
            // Hyprland leaves the pointer with what was pressed, past its edges, only while something has the keyboard: with no window there to
            // have it, this one may. Not another one in the meantime: as it takes the keyboard, the buttons are let go
            readonly property bool alone: !ToplevelManager.activeToplevel && (stage.hold || pin.dragging ? stage.hold?.plane === plane : plane.first)
            WlrLayershell.keyboardFocus: menu.open && plane.first || alone ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            MenuShortcuts { on: menu.open && plane.first; onPressed: name => menu.take(name) }
            mask: Region {
                item: plane.first && pin.born && !pin.leaving || stage.hold?.plane === plane ? card : null
                Region { item: plane.first && button.visible ? button : null }
            }
            Connections {
                target: contents.Window.window
                enabled: plane.frames < 3 || plane.lingers || stage.shown === plane && stage.spare.lingers
                function onFrameSwapped() {
                    if (stage.spare.lingers && plane.first) stage.spare.lingers = false;
                    if (card.imageStatus !== Image.Ready || Math.abs(win.width - plane.frame.width) > 1 || Math.abs(win.height - plane.frame.height) > 1) return;
                    if (++plane.frames < 3) { win.ask(); return; }
                    if (stage.turning && !plane.first) stage.turned();
                    else if (plane.first && !pin.born) { Shot.pinned(); pin.land(); }
                }
            }
            ClickGuard {}

            Item {
                id: contents
                anchors.fill: parent
                // Unseen it is still drawn, to be there at once
                opacity: pin.born && (plane.first || plane.lingers) ? 1 : 0.0015
                onOpacityChanged: win.ask()

                Item {   // one picture when it is seen through, or its shadow would show inside it
                    anchors.fill: parent
                    opacity: Math.max(0, Math.min(1, pin.shade))
                    layer.enabled: pin.shade < 0.999
                    transform: Scale {   // it steps back as it goes
                        readonly property real part: pin.leaving ? Theme.growFrom + (1 - Theme.growFrom) * Math.min(1, pin.shade / pin.clarity) : 1
                        origin.x: card.x + card.width / 2; origin.y: card.y + card.height / 2
                        xScale: part; yScale: part
                    }
                    PinCard {
                        id: card
                        x: win.place.x
                        y: win.place.y
                        width: pin.width
                        height: pin.height
                        source: pin.shot.url
                        full: pin.full
                        ratio: win.devicePixelRatio
                    }
                }
                MouseArea {
                    id: mouse
                    x: card.x; y: card.y; width: card.width; height: card.height
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: pressed && pin.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    // The window that was pressed stays where it is while the image goes
                    function spot(e) { const at = mapToItem(null, e.x, e.y); return Qt.point(at.x + plane.corner.x + stage.screen.x, at.y + plane.corner.y + stage.screen.y); }
                    onPressed: e => {
                        if (menu.open) { menu.open = false; return; }
                        if (e.button === Qt.LeftButton) stage.take(plane, spot(e));
                    }
                    onPositionChanged: e => { if (pressedButtons & Qt.LeftButton) stage.carry(spot(e)); }
                    onReleased: e => { if (e.button === Qt.LeftButton) stage.letGo(spot(e)); }
                    onCanceled: stage.letGo(Qt.point(pin.x + pin.width / 2, pin.y + pin.height / 2))
                    onClicked: e => { if (e.button === Qt.RightButton) menu.ask(mapToItem(null, e.x, e.y)); }
                    onWheel: e => stage.roll(e.angleDelta.y, spot(e))
                }
                Rectangle {   // on its corner, so that it covers little of the image, but always on the screen
                    id: button
                    readonly property int half: Theme.settingsButton / 2
                    width: Theme.settingsButton
                    height: width
                    radius: half
                    x: Math.min(card.x + card.width - half, stage.screen.width - plane.corner.x - width - 4)
                    y: Math.max(card.y - half, 4 - plane.corner.y)
                    color: Theme.ink(0.92, 0.92, 0)
                    border { width: 1; color: Theme.ink(0.12, 0.12, 1) }
                    visible: seen.value > 0.005
                    opacity: Math.max(0, Math.min(1, seen.value)) * push.shade
                    scale: push.factor
                    Spring { id: seen; target: plane.first && stage.hovered && !pin.dragging && !pin.leaving && pin.born ? 1 : 0 }
                    PressSpring { id: push; held: cross.pressed; contentSize: button.width }
                    Icon { anchors.centerIn: parent; path: Icons.close; size: Theme.smallIconSize; color: Theme.dark }
                    MouseArea { id: cross; anchors.fill: parent; hoverEnabled: true; onClicked: pin.close() }
                }
            }
        }
    }

    ContextMenu {
        id: menu
        readonly property var levels: ["100", "75", "50", "25"]
        area: stage.shown.item?.contentItem ?? null
        origin: Qt.point(stage.shown.corner.x, stage.shown.corner.y)
        title: "Screenshot"
        symbol: Icons.image
        commands: ["Copy", "", ...levels, "", "Close"]
        labels: Object.assign({}, ...levels.map(level => ({ [level]: "Opacity " + level + "%" })))
        symbols: Object.assign({ "Copy": Icons.copy }, ...levels.map((level, i) => ({ [level]: i === 0 ? Icons.opacity : "" })))
        ticked: levels.find(level => Math.abs(level / 100 - pin.clarity) < 0.01) ?? ""
        function ask(at) {
            Menus.opened(closer);
            next(() => show(at.x, at.y));
        }
        onChosen: command => {
            if (command === "Copy") Pins.copy(pin.number);
            else if (command === "Close") pin.close();
            else pin.clarity = command / 100;
        }
    }
    QtObject {   // for the other menus: one at a time
        id: closer
        readonly property bool open: menu.open
        function close() { menu.waiting = null; menu.open = false; }
    }
    DesktopCatcher { id: desk; screen: stage.screen; active: menu.open; onPressed: menu.open = false }
    HyprlandFocusGrab {
        active: menu.open
        windows: [stage.shown.item, menu, desk.item].filter(window => window)
        onCleared: menu.open = false
    }
}
