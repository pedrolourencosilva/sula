import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The dock, on the screen of the pointer (Dock.home): a line of marks at the bottom (or another side: Place), one per app, which grows into their icons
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
    readonly property real out: Math.max(Place.dockOut, away.value) * (reach + 24)     // going to another side or screen, or turned off
    readonly property bool here: Dock.isHome(modelData.name)
    onHereChanged: if (!here && away.value > 0.98) Qt.callLater(Dock.gone, modelData.name)   // it had not come in yet
    property bool come: !Dock.moved
    Spring {
        id: away; moves: true
        property bool late: false   // the glass is waited for, to come in with it, but not for long
        target: panel.come && (glass.ready || late) && panel.here ? 0 : 1
        onValueChanged: if (target === 1 && value > 0.98) Qt.callLater(Dock.gone, panel.modelData.name)
    }
    Timer { interval: 400; running: panel.come && !away.late; onTriggered: away.late = true }
    readonly property bool arrived: away.value < 0.2   // the names of the apps wait for it
    readonly property bool inUse: menu.open || dragged !== ""
    onInUseChanged: Dock.held = inUse ? modelData.name : ""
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

    // With more than fit on the screen, everything shrinks until it does, as in macOS. There is room left for
    // what grows under the pointer, and at both ends for a bar that crosses there.
    readonly property real most: screenLength - 2 * (Theme.dockFloat + Theme.dockPadding) - (Theme.dockZoom - 1) * Theme.dockReach
        - (Place.upright !== upright ? 2 * Place.edge(screen) : 0)
    readonly property real fit: Math.min(1, most / Math.max(1, length))
    Spring { id: fitting; moves: true; target: panel.fit }
    readonly property real iconSize: Theme.dockIcon * fitting.value
    readonly property real folded: Math.min(Theme.dockMarkSlot / Theme.dockSlot, fit)   // the line of marks, beside the icons at full size

    readonly property int reach: Theme.dockFloat + Theme.dockHeight - Math.round(Theme.dockIcon * (1 - fit))   // how high it gets
    readonly property bool free: !Dock.over(screen, Place.box(side, (screenLength - length * fit) / 2 - Theme.dockPadding, 0,
        length * fit + 2 * Theme.dockPadding, reach, screen.width, screen.height))   // no window over it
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
    readonly property bool wanted: opensFree || Options.dockAlwaysOpen || inside || names.over || menu.open || dragged !== ""
    property bool grown: false
    property string dragged: ""   // the app in the hand
    property string pointed: ""   // and the one under the pointer
    readonly property real spread: grow.grown()   // 0 a line, 1 the icons
    readonly property real iconsSeen: Math.max(0, Math.min(1, grow.value * 1.6 - 0.6))
    // For the pieces of the dock: DockApp, DockName and DockMenu
    readonly property alias menu: appMenu
    readonly property alias names: appName
    readonly property alias areaDepth: area.depth
    readonly property alias ink: marks.now         // of the marks
    readonly property alias noticed: notice.value  // 0 to 1: folded, the marks feel the pointer
    onWantedChanged: {
        Dock.look();
        if (wanted) {
            if (!grown && inside && !opensFree) Cove.toggle(true);
            rest.stop();
            grown = true;
        }
        else rest.restart();
    }
    // The glass keeps its picture of the windows while folded: a new one as the dock opens, and as the pointer comes to an open one
    onGrownChanged: if (grown) glass.refresh()
    onInsideChanged: if (inside && grown) glass.refresh()
    Component.onCompleted: { grown = wanted; reserve(); Qt.callLater(() => come = true); }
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
    StartsUnder { id: starts; screen: panel.screen; known: Dock.moved }
    WlrLayershell.layer: starts.layer   // under full screen windows
    // The same namespace with any background, so that a change does not rebuild the window. Its rules are in Blur.
    WlrLayershell.namespace: "sula-dock-plate"
    WlrLayershell.keyboardFocus: menu.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // its grab gives it the keys; Exclusive ends the grab
    MenuShortcuts { on: menu.open; onPressed: name => menu.take(name) }
    // Folded, the room at each side of the marks feels the pointer come along the edge, and they grow. Only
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
    HoverHandler {   // of the whole window, but the mask leaves only the area
        id: hover
        onHoveredChanged: panel.feel()
        onPointChanged: {
            panel.feel();
            if (hovered && panel.zooms) panel.pointer = panel.on(point.position);
        }
    }

    // The apps that show, with the closed ones on their way out. Only ever added to at the end: where
    // each one goes is worked out apart, so that none is made again when the order changes.
    property var shown: []
    onKeysChanged: {
        const fresh = keys.filter(key => !shown.includes(key));
        if (fresh.length > 0) shown = [...shown, ...fresh];
    }

    // Over a window the glass blurs, for its text not to mix with the icons. Hyprland does it, live, only under the plate.
    // A solid one that is see-through blurs everywhere. Once a window has asked for a part, a rule alone no longer blurs it.
    BackgroundEffect.blurRegion: !Blur.off && !(Options.liquid && (free || glass.whole)) && spread > 0.02 && Dock.plate > 0.5 ? under : null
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
        day: Theme.dockDay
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
        strip: underPart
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
        opacity: panel.iconsSeen   // with the icons, not in the line of marks
        visible: opacity > 0 && depth > 0.5
        layer.enabled: Dock.plate < 1
        layer.effect: DockShadow { strength: 1 - Dock.plate }
    }

    Repeater {
        model: ScriptModel { values: panel.shown }

        DockApp { dock: panel }
    }

    // The app in the hand goes where it is, among the pinned ones. Another is pinned there.
    function drag(key, hand) {
        const at = hand + length / 2 - head;
        const was = Dock.fixed.indexOf(key);
        if (was < 0 && (!Dock.entry(key) || at > fixed * Theme.dockSlot)) return;
        Dock.place(key, Math.max(0, Math.min(was < 0 ? fixed : fixed - 1, Math.floor(at / Theme.dockSlot))));
    }

    DockName { id: appName; dock: panel }

    function offer(app, along) {
        names.then(() => {
            Menus.opened(closer);
            menu.next(() => menu.offer(app, along));
            names.asking = false;
        });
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
    DockMenu { id: appMenu; dock: panel }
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
