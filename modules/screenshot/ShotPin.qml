import QtQuick
import Quickshell
import qs.common
import qs.services
import qs.common.state

// One pinned screenshot: a drag moves it, also to another screen, the wheel resizes it from the pointer and, with Ctrl, sees through it.
// Here is only where it is, in the coordinates of all the screens together. What draws it on each screen is a PinStage.
Scope {
    id: self
    required property int modelData
    readonly property int number: modelData
    readonly property var shot: Pins.all.find(one => one.id === number) ?? last
    property var last: null   // while it goes
    onShotChanged: if (shot) last = shot
    readonly property size full: shot.size       // as it was on the screen
    property string home: shot.screenName        // the screen it is on: the pointer's, when it is let go
    readonly property var screen: Quickshell.screens.find(one => one.name === home) ?? Quickshell.screens[0] ?? null
    onScreenChanged: if (screen && screen.name !== home) { home = screen.name; stay(); }   // unplugged

    property bool born: false      // it took the place of the small one in the corner
    property bool leaving: false
    property bool dragging: false
    property bool zooming: false
    property real clarity: 1       // as chosen
    readonly property real shade: fade.value
    readonly property real x: across.value
    readonly property real y: down.value
    readonly property real width: full.width * size.value
    readonly property real height: full.height * size.value
    readonly property bool moving: dragging || across.running || down.running || size.running

    // Where it is going
    readonly property real goalSize: size.target
    readonly property rect goal: Qt.rect(across.target, down.target, full.width * size.target, full.height * size.target)

    readonly property real most: screen ? Math.min(screen.width / full.width, screen.height / full.height) : 1
    readonly property real least: Math.min(1, most, 2 * Theme.settingsButton / Math.min(full.width, full.height))

    component Way: Spring {
        moves: true
        stiffness: self.zooming ? Theme.quickStiffness : Theme.springStiffness
        damping: self.zooming ? Theme.quickDamping : Theme.springDamping
    }
    Way { id: across; value: self.first.x; target: value }
    Way { id: down; value: self.first.y; target: value }
    Way { id: size; value: self.first.width / self.full.width; target: value }
    Spring {
        id: fade
        value: 1
        target: self.leaving ? 0 : self.clarity
        stiffness: self.leaving ? Theme.closeStiffness : Theme.quickStiffness
        damping: self.leaving ? Theme.closeDamping : Theme.quickDamping
        onRunningChanged: if (!running && self.leaving) Qt.callLater(Pins.remove, self.number)
    }
    readonly property rect first: Qt.rect(screen.x + shot.from.x, screen.y + shot.from.y, shot.from.width, shot.from.height)

    // Over where it was taken, as large as it was there. One of nearly all the screen goes to half of it
    readonly property rect landing: {
        const s = screen, to = shot.to, fits = to.width <= 0.75 * s.width && to.height <= 0.75 * s.height;
        const part = fits ? 1 : Math.max(least, Math.min(1, s.width / 2 / to.width, s.height / 2 / to.height));
        const w = to.width * part, h = to.height * part;
        return within(Qt.rect(s.x + to.x + (to.width - w) / 2, s.y + to.y + (to.height - h) / 2, w, h));
    }
    function within(r) {   // all of it on its screen, on whole points
        const s = screen;
        return Qt.rect(Math.round(Math.max(s.x, Math.min(s.x + s.width - r.width, r.x))), Math.round(Math.max(s.y, Math.min(s.y + s.height - r.height, r.y))), r.width, r.height);
    }
    function go(r) {
        across.target = r.x;
        down.target = r.y;
        size.target = r.width / full.width;
    }
    function land() { born = true; go(landing); }
    function stay() {   // on the screen it is on now
        zooming = false;
        const part = Math.max(least, Math.min(most, size.target));
        go(within(Qt.rect(across.target, down.target, full.width * part, full.height * part)));
    }
    function put(x, y) {   // in the hand
        across.target = x; across.snap();
        down.target = y; down.snap();
    }
    // At another size, with the same point of it under the pointer
    function sized(part, at) {
        part = Math.max(least, Math.min(most, part));
        const w = full.width * part, h = full.height * part, now = goal;
        return within(Qt.rect(at.x - (at.x - now.x) / now.width * w, at.y - (at.y - now.y) / now.height * h, w, h));
    }
    function touches(s) {
        const room = Theme.menuShadowReach + Theme.menuShadowDrop;
        return x - room < s.x + s.width && x + width + room > s.x && y - room < s.y + s.height && y + height + room > s.y;
    }
    function close() { if (leaving) return; Cove.tap(); leaving = true; }

    Variants {
        model: Quickshell.screens
        LazyLoader {
            required property var modelData
            active: modelData.name === self.home || self.moving && self.touches(modelData)
            PinStage { screen: modelData; pin: self }
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { if (self.born && !self.dragging) self.stay(); }
    }
}
