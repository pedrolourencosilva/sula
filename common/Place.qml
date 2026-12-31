pragma Singleton
import QtQuick
import Quickshell
import qs.common.options
import qs.common.state

// On which side of the screen the bar and the dock are: "top", "bottom", "left" or "right", the same on every screen.
// What comes out of them is worked out as if they were on top: `along` the bar, from the left or the top of the screen,
// and `away` from its edge. The functions here turn that into the screen's x and y.
Singleton {
    id: place

    // Where they are now. When another side is chosen they go out by their edge first, and come in by the new one.
    property string bar: "top"
    property string dock: "bottom"
    readonly property real barOut: Math.max(0, Math.min(1, barMove.value))     // 0 in its place, 1 out of the screen
    readonly property real dockOut: Math.max(0, Math.min(1, dockMove.value))
    Component.onCompleted: { bar = Options.barSide; dock = Options.dockSide; barMove.snap(); dockMove.snap(); apartMove.snap(); plateMove.snap(); }
    readonly property bool dockHere: Options.dockEnabled || dockOut < 0.98   // turned off, it goes out by its edge and is then unloaded
    // Let go on another side in Edit (Arrange.dropBar), before it is chosen: both go out already, and nothing else is worked out until what
    // moves there is still. The new side of three bars holds the shell for 13 to 34 ms (measured).
    property var next: null        // { bar, dock }
    readonly property string barTo: next?.bar ?? Options.barSide
    readonly property string dockTo: next?.dock ?? Options.dockSide
    property bool resting: false   // there: they come in once the one being edited is in its place, not while it comes
    function settle() {
        if (!next) return;
        const to = next;
        resting = true;
        Options.setSides(to.bar, to.dock);
        if (barMove.value > 0.98 && dockMove.value > (to.dock === dock ? -1 : 0.98)) { bar = to.bar; dock = to.dock; }   // first, or for a moment it is where it was
        next = null;
        turn();
    }
    property bool held: false      // the settings, open as a menu, go back into the bar before it goes
    readonly property bool turning: barTo !== bar || barOut > 0.02
    readonly property bool still: !resting && barOut === 0 && !barMove.running && !dockMove.running && bar === barTo && dock === dockTo
    Spring {
        id: barMove; moves: true
        target: place.barTo !== place.bar && !place.held || place.resting ? 1 : 0
        onValueChanged: if (target === 1 && value > 0.98) Qt.callLater(place.turn)
    }
    Spring {
        id: dockMove; moves: true
        target: place.dockTo !== place.dock || !Options.dockEnabled || place.resting ? 1 : 0
        onValueChanged: if (target === 1 && value > 0.98) Qt.callLater(place.turn)
    }
    // The style of the bar, as it changes: how far its menus are from being one piece with it, and how much of its own glass it has.
    // First the curves where a menu joins the bar straighten, then the top of the menu slides out from under it. Back, the same.
    Spring { id: apartMove; moves: true; target: Options.detachedMenus ? 1 : 0 }
    Spring { id: plateMove; target: Options.floatingBar ? 0 : 1 }
    readonly property real apart: Math.max(0, Math.min(1, apartMove.value))
    readonly property real joint: jointAt(apart)
    readonly property real clear: clearAt(apart)
    readonly property real plate: Math.max(0, Math.min(1, plateMove.value))
    function jointAt(apart) { return Math.max(0, 1 - 2 * apart); }   // 1: joined, with the whole curve
    function clearAt(apart) { return Math.max(0, 2 * apart - 1); }   // 1: off it, by its whole gap
    // Where the top of a menu is, from where it will be: until it is off the bar it goes on under it, further than its round edge
    function riseAt(apart, corner) { return -(1 - clearAt(apart)) * (corner + 24); }

    // When they trade sides, neither comes in where the other has not gone out yet.
    function turn() {
        if (next) return;
        const barGone = barMove.target === 1 && barMove.value > 0.98, dockGone = dockMove.target === 1 && dockMove.value > 0.98;
        const barGoes = barGone && (dock !== Options.barSide || dockGone), dockGoes = dockGone && (bar !== Options.dockSide || barGone);
        if (barGoes) bar = Options.barSide;
        if (dockGoes) dock = Options.dockSide;
    }
    readonly property bool upright: isUpright(bar)          // the bar stands at the left or the right
    readonly property bool dockUpright: isUpright(dock)

    function isUpright(side) { return side === "left" || side === "right"; }
    function isFar(side) { return side === "bottom" || side === "right"; }   // the edge where x or y ends

    // Where the bar ends on a screen, from its edge: 0 with no bar there
    function edge(screen) { return Menus.bars.some(one => one.screen?.name === screen?.name) ? Theme.barHeight : 0; }

    // How far from the left and top of the screen a window over all the room that is left starts: the bar may take some
    // of it, and a dock that makes room too
    function inset(screen, width, height) {
        const x = upright ? edge(screen) : 0, y = upright ? 0 : edge(screen);
        return Qt.point((bar === "left" ? x : 0) + (dock === "left" ? screen.width - width - x : 0),
                        (bar === "top" ? y : 0) + (dock === "top" ? screen.height - height - y : 0));
    }

    // A box in a window (or a screen) of this size that touches the edge of `side`
    function box(side, along, away, length, depth, width, height) {
        switch (side) {
        case "bottom": return Qt.rect(along, height - away - depth, length, depth);
        case "left": return Qt.rect(away, along, depth, length);
        case "right": return Qt.rect(width - away - depth, along, depth, length);
        default: return Qt.rect(along, away, length, depth);
        }
    }
    // Boxes in a piece of width by height, as MenuGlass takes its plates: along the bar and away from it
    function plates(side, boxes, width, height) {
        return boxes.map(p => side === "left" || side === "right"
            ? Qt.rect(p.y, side === "right" ? width - p.x - p.width : p.x, p.height, p.width)
            : Qt.rect(p.x, side === "bottom" ? height - p.y - p.height : p.y, p.width, p.height));
    }
    // And back: how far along and away a point of it is
    function alongOf(side, x, y) { return isUpright(side) ? y : x; }
    function awayOf(side, x, y, width, height) {
        return side === "bottom" ? height - y : side === "left" ? x : side === "right" ? width - x : y;
    }

    // For the shaders. From a point (along, away), counted from `along` and `away` on the screen, to a picture:
    // offset and scale, `scale` and `offset` being those from the screen to it. Upright, the shader swaps the two first.
    function picture(side, along, away, width, height, offset, scale) {
        switch (side) {
        case "bottom": return Qt.vector4d(offset.x + along * scale.x, offset.y + (height - away) * scale.y, scale.x, -scale.y);
        case "left": return Qt.vector4d(offset.x + away * scale.x, offset.y + along * scale.y, scale.x, scale.y);
        case "right": return Qt.vector4d(offset.x + (width - away) * scale.x, offset.y + along * scale.y, -scale.x, scale.y);
        default: return Qt.vector4d(offset.x + along * scale.x, offset.y + away * scale.y, scale.x, scale.y);
        }
    }
    // A direction on the screen, as (along, away)
    function direction(side, x, y) {
        switch (side) {
        case "bottom": return Qt.vector2d(x, -y);
        case "left": return Qt.vector2d(y, x);
        case "right": return Qt.vector2d(y, -x);
        default: return Qt.vector2d(x, y);
        }
    }
}
