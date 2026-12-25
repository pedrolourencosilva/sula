import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.menus
import qs.options
import qs.pieces
import qs.services
import qs.state
import "../state/search.js" as Find

// The dock of one screen: a line of marks at the bottom (or another side: Place), one per app, which grows into their icons
// with the pointer there, or where no window is over it. It has the room between the windows and
// the edge of the screen, so it reserves none. Where things are is worked out along the dock, from its middle, and away
// from its edge.
PanelWindow {
    id: panel
    required property var modelData
    screen: modelData

    readonly property string side: Place.dock
    readonly property bool upright: Place.dockUpright
    readonly property real screenLength: upright ? screen.height : screen.width
    readonly property real windowLength: upright ? height : width
    readonly property real windowDepth: upright ? width : height
    readonly property real out: Place.dockOut * (reach + 24)     // going to another side, or turned off
    function box(along, away, length, depth) { return Place.box(side, along, away, length, depth, width, height); }
    function on(point) { return (upright ? point.y : point.x) - middle; }   // along, from the middle
    // Where this window is on the screen. The zone of a bar at a side moves it, when it is not left out of them.
    readonly property point origin: {
        const drift = roomy && Place.upright !== upright ? (Place.isFar(Place.bar) ? -1 : 1) * Theme.barHeight / 2 : 0;
        const at = Place.box(side, (screenLength - windowLength) / 2 + drift, 0, windowLength, windowDepth, screen.width, screen.height);
        return Qt.point(at.x, at.y);
    }

    readonly property var keys: Dock.keys
    readonly property int fixed: Dock.fixed.length
    // Three sections, with a gap between those there are: Search, the pinned apps, the others
    readonly property int ahead: Dock.finding ? 1 : 0
    function gaps(index) { return ((ahead > 0 && index >= ahead ? 1 : 0) + (fixed > 0 && index >= ahead + fixed ? 1 : 0)) * Theme.dockGap; }
    readonly property real head: ahead * (Theme.dockSlot + Theme.dockGap)   // where the pinned ones begin
    readonly property real length: keys.length * Theme.dockSlot + gaps(keys.length - 1)
    function offset(index) { return (index + 0.5) * Theme.dockSlot + gaps(index); }

    // With more than fit on the screen, everything shrinks until it does, as in macOS (Pedro, 2026-12-25). There is room left for
    // what grows under the pointer, and at both ends for a bar that crosses there.
    readonly property real most: screenLength - 2 * (Theme.dockFloat + Theme.dockPadding) - (Theme.dockZoom - 1) * Theme.dockReach
        - (Place.upright !== upright ? 2 * Place.edge(screen) : 0)
    readonly property real fit: Math.min(1, most / Math.max(1, length))
    Spring { id: fitting; moves: true; target: panel.fit }
    readonly property real iconSize: Theme.dockIcon * fitting.value
    readonly property real folded: Math.min(Theme.dockMarkSlot / Theme.dockSlot, fit)   // the line of marks, beside the icons at full size

    readonly property int reach: Theme.dockFloat + Theme.dockHeight - Math.round(Theme.dockIcon * (1 - fit))   // how high it gets
    readonly property bool free: !Dock.over(screen, Place.box(side, (screenLength - length * fit) / 2 - Theme.dockPadding, 0, length * fit + 2 * Theme.dockPadding, reach, screen.width, screen.height))
    // The ink of the marks: on the wallpaper white or dark by the light of it there, as the floating bar's; over a window,
    // or on a solid plate, that of the theme. A window mostly ends above the line of marks.
    BarTone.Tint {
        id: marks
        readonly property real half: (panel.length * panel.fit / 2 + Theme.dockPadding) / panel.screenLength
        readonly property var behind: BarTone.part(panel.side, 0.5 - half, 0.5 + half)
        readonly property bool covered: Dock.over(panel.screen, Place.box(panel.side, panel.screenLength * (0.5 - half), (panel.grown ? Theme.dockFloat : 0) + (Theme.dockEdge - 3) / 2,
            panel.screenLength * 2 * half, 3, panel.screen.width, panel.screen.height))
        function over(window) { return !window && behind.length > 0 && (Options.liquid || Dock.plate < 0.5) ? BarTone.inkOver(behind) : Theme.text; }
        to: over(covered)
    }
    BarTone.Tint { id: lineInk; to: marks.over(!panel.free) }   // of the line between the apps, level with the icons
    readonly property bool opensFree: free && Options.dockOpenOnFreeScreen
    readonly property bool wanted: opensFree || Options.dockAlwaysOpen || inside || menu.open || dragged !== ""
    property bool grown: false
    property string dragged: ""   // the app in the hand
    property string pointed: ""   // and the one under the pointer
    readonly property real spread: grow.grown()   // 0 a line, 1 the icons
    onWantedChanged: {
        Dock.look();
        if (wanted) {
            if (!grown && inside && !opensFree) Cove.toggle(true);
            rest.stop();
            grown = true;
        }
        else rest.restart();
    }
    Component.onCompleted: { grown = wanted; reserve(); }
    Timer { id: rest; interval: 250; onTriggered: panel.grown = false }
    Spring { id: grow; target: panel.grown ? 1 : 0 }
    Spring { id: extent; moves: true; target: panel.length }

    // The icons grow near the pointer, and make room: the point under the pointer stays where it is.
    readonly property bool zooms: Theme.dockZoom > 1 && !Accessibility.reduceMotion
    property real pointer: 0   // from the middle
    Spring { id: pull; moves: true; target: panel.zooms && panel.grown && hover.hovered && panel.dragged === "" && !menu.open ? 1 : 0 }
    readonly property real zoom: (Theme.dockZoom - 1) * Math.max(0, pull.value) * Math.max(0, spread)
    function growth(x) {   // of an icon there: 0 is none
        const far = Math.abs(x - pointer) / Theme.dockReach;
        return zoom > 0 && far < 1 ? zoom * (1 + Math.cos(Math.PI * far)) / 2 : 0;
    }
    function moved(x) {   // where it goes: the sum of the growth from the pointer to it
        if (zoom <= 0) return x;
        const far = Math.max(-1, Math.min(1, (x - pointer) / Theme.dockReach));
        return x + zoom * Theme.dockReach / 2 * (far + Math.sin(Math.PI * far) / Math.PI);
    }

    readonly property real raised: Theme.dockFloat * Math.max(0, spread) - out
    function mix(a, b) { return a + (b - a) * panel.spread; }
    readonly property real squeeze: mix(folded, fitting.value)
    readonly property real middle: windowLength / 2

    visible: keys.length > 0 || shown.length > 0
    color: "transparent"
    anchors { bottom: side === "bottom"; top: side === "top"; left: side === "left"; right: side === "right" }
    // Always open, it may keep its height for itself: windows then end above it
    readonly property bool roomy: Options.dockEnabled && Options.dockAlwaysOpen && Options.dockMakeRoom
    // In this order: setting the zone makes the mode Normal, and then the bar on the same side pushes this window
    function reserve() {
        exclusiveZone = roomy ? reach : 0;
        exclusionMode = roomy ? ExclusionMode.Normal : ExclusionMode.Ignore;
    }
    // The windows grow or shrink with no event of Hyprland's: ask where they are, again once they settle
    onRoomyChanged: { reserve(); Dock.look(); resettled.restart(); }
    Timer { id: resettled; interval: 500; onTriggered: Dock.look() }
    // In steps, so that it hardly ever changes size.
    readonly property real longest: Math.min(screenLength, Math.ceil((length * fit + 200) / 256) * 256)
    readonly property real deepest: Theme.dockFloat + Theme.dockHeight + 24   // the icons grow out of it
    implicitWidth: upright ? deepest : longest
    implicitHeight: upright ? longest : deepest
    WlrLayershell.layer: WlrLayer.Top   // under full screen windows
    // The same namespace with any background, so that a change does not rebuild the window. Its rules are in Blur.
    WlrLayershell.namespace: "sula-dock-plate"
    WlrLayershell.keyboardFocus: menu.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // its grab gives it the keys; Exclusive ends the grab
    MenuShortcuts { on: menu.open; onPressed: name => menu.take(name) }
    // Folded, the room at each side of the marks feels the pointer come along the edge, and they grow (Pedro, 2026-12-24). Only
    // over the wallpaper: a window that reaches the edge keeps its clicks.
    readonly property bool feels: !grown && !marks.covered
    mask: Region { item: area; Region { item: panel.feels ? sides : null } }
    Item {
        id: sides
        readonly property rect at: panel.box(0, 0, panel.windowLength, Theme.dockEdge)
        x: at.x; y: at.y; width: at.width; height: at.height
        MouseArea { anchors.fill: parent; enabled: panel.feels; acceptedButtons: Qt.RightButton
            onClicked: e => { const at = mapToItem(panel.contentItem, e.x, e.y); Menus.again(panel.screen, Qt.point(panel.origin.x + at.x, panel.origin.y + at.y)); } }
    }
    property bool inside: false   // over the dock itself. Not a binding: it unfolds the dock, on which it depends
    function feel() { inside = hover.hovered && (!feels || Math.abs(on(hover.point.position)) <= area.length / 2); }
    onFeelsChanged: feel()
    Spring { id: notice; moves: true; target: panel.feels && hover.hovered ? 1 : 0 }
    ClickGuard {}
    FreeUploads { inside: area; running: true }
    HoverHandler { id: hover; onHoveredChanged: panel.feel(); onPointChanged: { panel.feel(); if (hovered && panel.zooms) panel.pointer = panel.on(point.position); } }   // of the whole window, but the mask leaves only the area

    // The apps that show, with the closed ones on their way out. Only ever added to at the end: where
    // each one goes is worked out apart, so that none is made again when the order changes.
    property var shown: []
    onKeysChanged: {
        const fresh = keys.filter(key => !shown.includes(key));
        if (fresh.length > 0) shown = [...shown, ...fresh];
    }

    // Over a window the glass blurs, for its text not to mix with the icons. Hyprland does it, live, only under the plate.
    // A solid one that is see-through blurs everywhere. Once a window has asked for a part, a rule alone no longer blurs it.
    BackgroundEffect.blurRegion: !Blur.off && !(Options.liquid && free) && spread > 0.02 && Dock.plate > 0.5 ? under : null
    Region {
        id: under
        x: Math.round(glass.x)
        y: Math.round(glass.y)
        width: Math.round(glass.width)
        height: Math.round(glass.height)
        radius: Math.round(Math.min(glass.radius, glass.thickness / 2))
    }

    AppGlass {   // the glass, off the edge
        id: glass
        readonly property real half: extent.value * panel.squeeze / 2 + Theme.dockPadding
        readonly property real begin: panel.moved(-half)
        readonly property real length: panel.moved(half) - begin
        readonly property rect at: panel.box(panel.middle + begin, panel.raised, length, Math.max(0, (Theme.dockHeight - Theme.dockIcon + panel.iconSize) * panel.spread))
        x: at.x; y: at.y; width: at.width; height: at.height
        upright: panel.upright
        visible: thickness > 0.5 && opacity > 0
        opacity: Dock.plate * grow.veil()
        screen: panel.screen
        place: Qt.point(panel.origin.x + x, panel.origin.y + y)
        free: panel.free
        underPart: Place.box(panel.side, 0, 0, panel.screenLength, panel.reach + 48, panel.screen.width, panel.screen.height)
    }

    AppShelf {
        readonly property rect at: panel.box(panel.middle + glass.begin, panel.raised, glass.length, Theme.shelfHeight * Math.max(0, panel.spread))
        x: at.x; y: at.y; width: at.width; height: at.height
        upright: panel.upright
        opacity: Dock.shelf * grow.veil()
    }

    Item {
        id: area
        readonly property real length: Math.max(160, panel.length * (panel.grown ? panel.fit : panel.folded) + 2 * Theme.dockPadding
            + (panel.zooms && panel.grown ? (Theme.dockZoom - 1) * Theme.dockReach : 0))
        readonly property real depth: panel.grown ? panel.reach : Theme.dockEdge   // down to the edge of the screen, which is easy to hit
        readonly property rect at: panel.box(panel.middle - length / 2, 0, length, depth)
        x: at.x; y: at.y; width: at.width; height: at.height
    }

    Divider { wanted: panel.ahead > 0 && panel.keys.length > panel.ahead; spot: panel.head - Theme.dockGap / 2 }
    Divider { wanted: panel.fixed > 0 && panel.keys.length > panel.ahead + panel.fixed; spot: panel.head + panel.fixed * Theme.dockSlot + Theme.dockGap / 2 }
    component Divider: Rectangle {   // the line between two sections, in the middle of the gap
        id: divider
        property bool wanted: false
        property real spot: 0   // from the start of the dock
        Spring { id: dividerSize; moves: true; target: divider.wanted ? 1 : 0 }
        Spring { id: dividerSpot; moves: true; target: divider.spot - panel.length / 2 }
        readonly property real depth: Theme.dockDivider * fitting.value * Math.max(0, dividerSize.value)
        readonly property rect at: panel.box(panel.middle + panel.moved(dividerSpot.value * panel.squeeze) - 0.5,
            panel.raised + Theme.dockEdge + panel.iconSize / 2 - depth / 2, 1, depth)   // level with the icons
        x: at.x; y: at.y; width: at.width; height: at.height
        color: Qt.alpha(lineInk.now, Theme.disabled.a)
        opacity: Math.max(0, Math.min(1, grow.value * 1.6 - 0.6))   // with the icons, not in the line of marks
        visible: opacity > 0 && depth > 0.5
        layer.enabled: Dock.plate < 1
        layer.effect: DockShadow { strength: 1 - Dock.plate }
    }

    Repeater {
        model: ScriptModel { values: panel.shown }

        Item {
            id: app
            required property string modelData
            readonly property string key: modelData
            readonly property int index: panel.keys.indexOf(key)   // -1: on its way out
            readonly property var windows: Dock.windows(key)
            readonly property bool focused: windows.some(w => w.activated)
            readonly property bool held: panel.dragged === key
            property real hand: 0   // where it is held

            property bool born: false
            function begin() { born = true; }
            Component.onCompleted: Qt.callLater(app.begin)   // not called if it is already gone
            Spring { id: size; target: app.born && app.index >= 0 ? 1 : 0; onRunningChanged: app.leave() }
            function leave() { if (index < 0 && !size.running && size.value < 0.01) panel.shown = panel.shown.filter(k => k !== key); }

            HandSpring { id: spot; moves: true }
            readonly property real goal: index >= 0 ? panel.offset(index) - panel.length / 2 : spot.target
            onGoalChanged: spot.target = goal

            readonly property real rest: (held ? hand : spot.value) * panel.squeeze
            readonly property real bigger: panel.growth(rest)
            readonly property real room: Theme.dockSlot * panel.squeeze / 2
            readonly property real first: panel.moved(rest - room)
            readonly property real length: panel.moved(rest + room) - first   // up to the next one
            readonly property rect at: panel.box(panel.middle + first, 0, length, area.depth)
            x: at.x; y: at.y; width: at.width; height: at.height
            z: held ? 1 : 0
            function box(away, length, depth) { return Place.box(panel.side, (app.length - length) / 2, away, length, depth, width, height); }

            Item {
                id: picture
                readonly property real rise: up.value * Theme.dockLift
                readonly property real away: panel.mix(Theme.dockEdge / 2, Theme.dockEdge + panel.iconSize * (1 + app.bigger) / 2) + rise + panel.raised
                readonly property rect at: app.box(away - width / 2, width, width)
                x: at.x; y: at.y
                // As large as it gets, to be sharp there too
                width: Math.round(Theme.dockIcon * Theme.dockZoom)
                height: width
                visible: panel.spread > 0.02
                opacity: Math.max(0, Math.min(1, grow.value * 1.6 - 0.6)) * Math.max(0, Math.min(1, size.value))
                scale: panel.mix(0.3, 1) * Math.max(0, size.still(1)) * (1 + app.bigger) * (1 + knock.value) * panel.iconSize / width * push.factor
                PressSpring { id: push; held: mouse.pressed; contentSize: panel.iconSize * (1 + app.bigger) }
                Spring { id: up; moves: true; target: app.held || (!Accessibility.reduceMotion && !panel.zooms && panel.pointed === app.key && panel.grown) ? 1 : 0 }
                Spring { id: knock; moves: true }   // a push inwards when it opens the app, and back

                AppIcon {
                    id: image
                    anchors.fill: parent
                    source: Dock.icon(app.key)
                    asynchronous: true
                    mipmap: true
                    // With no glass, a shadow keeps them apart from the wallpaper. Drawn once at this
                    // size: growing only scales it, so it costs nothing while they move.
                    layer.enabled: Dock.plate < 1
                    layer.smooth: true
                    layer.mipmap: true
                    layer.effect: DockShadow { strength: 1 - Dock.plate }
                }
                Icon { visible: image.source.toString() === ""; anchors.centerIn: parent; path: Icons.apps; size: parent.width * 0.8 }
            }

            // A thin white line has to show on a white wallpaper. Not a DockShadow: that needs layers of its
            // own for each mark, on every screen, and this is worked out in one pass.
            RectangularShadow {
                anchors.fill: mark
                radius: mark.radius
                blur: 10
                offset: Qt.vector2d(0, 1)
                color: Qt.rgba(0, 0, 0, 0.45 * mark.color.a)
            }
            Rectangle {   // the mark
                id: mark
                readonly property real thick: 3 + 2 * Math.max(0, notice.value) * (1 - Math.max(0, Math.min(1, panel.spread)))
                readonly property rect at: app.box((Theme.dockEdge - thick) / 2 + panel.raised, (Theme.dockMark * Math.min(1, panel.squeeze * Theme.dockSlot / Theme.dockMarkSlot) + 1.5 * (thick - 3)) * Math.max(0, size.grown()), thick)
                x: at.x; y: at.y; width: at.width; height: at.height
                radius: thick / 2
                color: Qt.alpha(marks.now, Math.max(0, strength.value))
                // While the app opens, it breathes: each time the spring arrives, it rests, then turns back.
                readonly property bool starting: Dock.isStarting(app.key)
                property bool beat: false
                onStartingChanged: beat = true
                Spring {
                    id: strength
                    target: mark.starting ? (mark.beat ? Theme.text.a : Theme.disabled.a)
                        : app.focused ? Theme.text.a : app.windows.length > 0 ? Theme.disabled.a + 0.1 : panel.grown ? 0 : 0.18
                    onRunningChanged: if (!running && mark.starting) breath.restart()
                }
                Timer { id: breath; interval: Theme.dockBreath; onTriggered: if (mark.starting) mark.beat = !mark.beat }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                enabled: app.index >= 0
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                property real from: 0
                property bool moved: false
                property int turned: 0

                onContainsMouseChanged: {
                    if (containsMouse) panel.pointed = app.key;
                    else if (panel.pointed === app.key) panel.pointed = "";
                }
                onPressed: e => {
                    from = panel.on(mapToItem(panel.contentItem, e.x, e.y)) / panel.squeeze;
                    moved = false;
                    if (e.button === Qt.RightButton) panel.quiet();
                }
                onPositionChanged: e => {
                    if (!(pressedButtons & Qt.LeftButton) || menu.open || app.key === Dock.finder) return;   // that one keeps its place
                    const now = panel.on(mapToItem(panel.contentItem, e.x, e.y)) / panel.squeeze;
                    if (!moved && Math.abs(now - from) < 8) return;
                    if (!moved) { moved = true; from -= spot.value; panel.dragged = app.key; }
                    app.hand = Math.max(-panel.length / 2, Math.min(panel.length / 2, now - from));
                    spot.follow(app.hand);
                    panel.drag(app.key, app.hand);
                }
                onReleased: { drop(); if (!containsMouse) panel.asking = false; }
                onCanceled: { drop(); panel.asking = false; }
                function drop() {
                    if (!app.held) return;
                    spot.velocity = spot.speed();
                    spot.value = app.hand;
                    panel.dragged = "";
                    spot.start();
                    Dock.save();
                }
                onClicked: e => {
                    if (moved) return;
                    if (menu.open) { menu.open = false; return; }
                    if (e.button !== Qt.RightButton) Cove.tap();
                    const opens = e.button === Qt.MiddleButton || (e.button === Qt.LeftButton && app.windows.length === 0);
                    if (opens) { knock.velocity = -Theme.dockKnock; knock.start(); }
                    if (app.key === Dock.finder) { if (e.button === Qt.RightButton) panel.offer(app.key, panel.middle + app.first + app.length / 2); else Launch.toggle(panel.screen.name); }
                    else if (e.button === Qt.LeftButton) Dock.press(app.key);
                    else if (e.button === Qt.MiddleButton) Dock.launch(app.key);
                    else panel.offer(app.key, panel.middle + app.first + app.length / 2);
                }
                onWheel: e => {   // touchpads send many small steps
                    turned += e.angleDelta.y;
                    if (Math.abs(turned) < 120) return;
                    Dock.cycle(app.key, turned > 0 ? -1 : 1);
                    turned = 0;
                }
            }
        }
    }

    // The app in the hand goes where it is, among the pinned ones. Another is pinned there.
    function drag(key, hand) {
        const at = hand + length / 2 - head;
        const was = Dock.fixed.indexOf(key);
        if (was < 0 && (!Dock.entry(key) || at > fixed * Theme.dockSlot)) return;
        Dock.place(key, Math.max(0, Math.min(was < 0 ? fixed : fixed - 1, Math.floor(at / Theme.dockSlot))));
    }

    // The name of the one under the pointer. A window of its own, like the right click menus: in
    // this one, it would have the colours of the wallpaper (xray).
    PopupWindow {
        id: names
        visible: fade.value > 0.005 || panel.clearing > 0
        color: "transparent"
        mask: Region {}   // clicks go through
        anchor.item: panel.contentItem
        // On the inner side of the dock, as long as it
        readonly property real depth: panel.upright ? 280 : 64
        readonly property rect at: panel.box(0, panel.reach, panel.windowLength, depth)
        anchor.rect { x: names.at.x; y: names.at.y + (panel.side === "bottom" ? names.depth : 0); width: 1; height: 1 }
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: (panel.side === "bottom" ? Edges.Top : Edges.Bottom) | Edges.Right
        implicitWidth: panel.upright ? depth : panel.windowLength
        implicitHeight: panel.upright ? panel.windowLength : depth

        PopupGlass {
            id: tip
            readonly property bool wanted: panel.pointed !== "" && panel.grown && !menu.shown && menu.waiting === null && !panel.asking && !panel.leaving && panel.dragged === ""
            property string key: ""
            readonly property real goal: panel.offset(Math.max(0, panel.keys.indexOf(key))) - panel.length / 2
            function whole(v) { return Math.round(v * names.devicePixelRatio) / names.devicePixelRatio; }   // sharp edges
            Connections {
                target: panel
                function onPointedChanged() {
                    if (panel.pointed === "") return;
                    panel.asking = false;   // whatever became of the last press
                    slide.quick = true;
                    tip.key = panel.pointed;
                    if (fade.value < 0.05) slide.snap();
                }
            }
            QuickSpring { id: fade; quick: panel.leaving; target: tip.wanted ? 1 : 0; onValueChanged: if (panel.leaving && value < 0.05) panel.empty() }
            // To the next icon as fast as the bar's labels follow each other; with the dock, as it grows or shrinks
            QuickSpring { id: slide; moves: true; target: tip.goal; onRunningChanged: if (!running) quick = false }
            opacity: Math.max(0, Math.min(1, fade.value))
            transformOrigin: ({ top: Item.Top, left: Item.Left, right: Item.Right })[panel.side] ?? Item.Bottom
            scale: 0.7 + 0.3 * fade.still(1)   // out of the icon, as the bar's tooltips
            readonly property real across: panel.upright ? height : width
            readonly property rect at: Place.box(panel.side, panel.middle + panel.moved(slide.value * panel.squeeze) - across / 2, 4 + 4 * fade.still(1) + panel.zoom * panel.iconSize * 0.6,
                across, panel.upright ? width : height, names.width, names.height)
            x: whole(at.x)
            y: whole(at.y)
            width: Math.min(names.width - 48, Math.ceil(label.implicitWidth) + 24)
            height: 32
            screen: panel.screen
            place: Qt.point(panel.origin.x + names.at.x + x, panel.origin.y + names.at.y + y)
            Label { id: label; anchors.centerIn: parent; width: Math.min(implicitWidth, tip.width - 20); elide: Text.ElideRight; text: Dock.name(tip.key) }
        }
    }

    // The menu's glass is a picture of the screen, and the name would be a stain in it: the name leaves in about 50 ms, as the
    // button goes down, and the menu waits for that to be drawn.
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
        enabled: panel.clearing > 0
        function onFrameSwapped() {
            if (--panel.clearing > 0) { tip.Window.window.update(); return; }
            const job = panel.afterwards;
            panel.afterwards = null;
            job?.();
        }
    }
    function offer(app, along) {
        const go = () => {
            Menus.opened(closer);
            menu.next(() => menu.offer(app, along));
            asking = false;
        };
        quiet();
        if (leaving || clearing > 0) afterwards = go;
        else go();
    }
    function offerAt(at) {   // of the icon at a point of this window, if there is one
        const along = on(at) / squeeze + length / 2;
        const index = keys.findIndex((key, i) => Math.abs(offset(i) - along) <= Theme.dockSlot / 2);
        if (index >= 0) offer(keys[index], middle + (offset(index) - length / 2) * squeeze);
    }
    QtObject {   // for the other menus: one at a time
        id: closer
        readonly property bool open: menu.open
        function close() { menu.waiting = null; menu.open = false; }
    }
    Connections {
        target: Menus
        function onOverDock(ask) {   // the click did not get here
            if (ask.screen !== panel.screen || Arrange.screen === panel.screen.name) return;   // or under the desktop being edited
            const at = Qt.point(ask.at.x - panel.origin.x, ask.at.y - panel.origin.y);
            if (at.x < area.x || at.x >= area.x + area.width || at.y < area.y || at.y >= area.y + area.height) return;
            ask.taken = true;
            panel.offerAt(at);
        }
    }
    ContextMenu {
        id: menu
        property string key: ""
        property var listed: []   // the windows it offers
        area: panel.contentItem
        origin: panel.origin
        side: panel.side   // out of the dock
        centred: true   // on the icon
        title: Dock.name(key)
        appIcon: Dock.icon(key)
        function offer(app, along) {
            key = app;
            const own = Dock.commands(app), many = Dock.windows(app).length;
            // Its windows first, the last used on top, when there is more than one: as many as the screen has room for, up to 10.
            // The launcher has them all
            const room = Math.floor((panel.screen.height - panel.reach - 2 * pad) / Theme.menuRowHeight) - own.length - 2;
            listed = many > 1 ? Launch.windowsOf(app).slice(0, Math.max(2, Math.min(10, room))) : [];
            const names = {}, places = {}, icons = {};
            listed.forEach((window, i) => {
                names["window:" + i] = Find.shortTitle(window.title, title) || title;
                places["window:" + i] = Launch.placeOf(window);
                icons["window:" + i] = Icons.plateWide;
            });
            labels = names;
            notes = places;
            symbols = icons;
            strong = "window:" + listed.findIndex(window => window.activated);
            commands = listed.length > 0 ? [...Object.keys(names), "", ...own] : own;
            note = many === 0 ? "" : many === 1 ? "1 window" : many + " windows";
            const at = panel.box(along, panel.reach + 8, 0, 0);
            show(at.x, at.y);
        }
        onChosen: command => {
            if (!command.startsWith("window:")) { Dock.run(key, command); return; }
            const window = listed[Number(command.slice(7))];
            if (Dock.windows(key).includes(window)) Dock.go(window);   // not one closed meanwhile
        }
    }
    Connections { target: Menus; function onLeft(screenName) { if (screenName === panel.screen?.name) menu.open = false; } }
    HyprlandFocusGrab {
        active: menu.open
        windows: [panel, menu, desk.item].filter(window => window)
        onCleared: menu.open = false
    }
    DesktopCatcher { id: desk; screen: panel.screen; active: menu.open; onPressed: menu.open = false }
    MouseArea {   // a press on the rest of the dock closes the menu; the right button opens that of another icon. Not when it is
        // let go: as the grab ends, Hyprland gives the pointer back to the window behind, and that never gets here
        anchors.fill: area
        z: 2
        enabled: menu.open
        acceptedButtons: Qt.AllButtons
        onPressed: e => {
            menu.open = false;
            if (e.button === Qt.RightButton) panel.offerAt(mapToItem(panel.contentItem, e.x, e.y));
        }
    }
}
