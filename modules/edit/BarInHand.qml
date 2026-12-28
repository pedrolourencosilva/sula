import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.common.options
import qs.common.state

// The bar while it is dragged to another side. It gathers from both ends into the hand, turns there as it comes near an upright
// side, and let go it unrolls along the edge. Then the real one, which has changed side meanwhile with nobody to see it, takes over.
// Where it would go is outlined, and where the dock would, if it is there.
Item {
    id: hand
    required property var edit   // the EditDesktop
    readonly property bool away: Arrange.barAway && edit.editing
    readonly property bool held: away && Arrange.barHeld
    readonly property string to: Arrange.barTo
    readonly property bool upright: Place.isUpright(to)
    readonly property real thick: Theme.barHeight
    readonly property real half: Theme.editDoneWidth / 2   // of what is in the hand
    readonly property color ink: Options.floatingBar ? Theme.paperPopup : BarTone.barInk   // floating, it is edited in the dark: light, as its pieces
    readonly property real length: upright ? height : width
    // Held it is seen at once; let go, it goes as the real one comes
    Spring { id: sight; target: hand.away ? 1 : 0 }
    visible: away || sight.value > 0.002
    onVisibleChanged: if (!visible) Place.resting = false
    Component.onDestruction: Place.resting = false

    function line(side) { return side === "top" || side === "left" ? thick / 2 : (side === "bottom" ? height : width) - thick / 2; }   // the middle of a bar there
    onAwayChanged: if (away) {
        const from = Arrange.barFrom, stands = Place.isUpright(to), along = stands ? from.y : from.x;
        sight.value = Options.floatingBar ? 0 : 1;   // floating, it had none
        settled.stop();
        // As the bar is: from where it was taken to its ends
        before.value = along; after.value = (stands ? height : width) - along;
        turn.value = stands ? 90 : 0;
        offX.value = stands ? line(to) - from.x : 0; offY.value = stands ? 0 : line(to) - from.y;
        round.value = 0;
        for (const spring of [before, after, turn, offX, offY, round]) { spring.velocity = 0; spring.span = Math.max(1, Math.abs(spring.target - spring.value)); spring.start(); }
        atX.snap(); atY.snap();
    }
    onHeldChanged: if (away && !held) { atX.letGo(); atY.letGo(); }
    function take(at) {   // on its way: from where it is, without a jump
        const x = atX.value + offX.value, y = atY.value + offY.value;
        if (!Arrange.catchBar(at)) return false;
        atX.snap(); atY.snap();
        for (const [spring, by] of [[offX, x - at.x], [offY, y - at.y]]) { spring.value = by; spring.velocity = 0; spring.span = Math.max(1, Math.abs(by)); spring.start(); }
        return true;
    }
    MouseArea {
        anchors.fill: parent
        visible: hand.away
        property bool mine: false
        cursorShape: hand.held ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onPressed: e => mine = hand.take(Qt.point(e.x, e.y))   // anywhere: it is too fast to aim at, and there is nothing else to press
        onPositionChanged: e => { if (mine) Arrange.carryBar(Qt.point(e.x, e.y), hand.width, hand.height); }
        onReleased: { if (mine) Arrange.dropBar(); mine = false; }
        onCanceled: { if (mine) Arrange.keepBar(); mine = false; }
    }

    // What the hand has it by, and how far it goes to both sides of that
    readonly property point spot: Arrange.pointer
    readonly property real along: Math.max(0, Math.min(length, upright ? spot.y : spot.x))
    HandSpring { id: atX; moves: true; target: hand.held || !hand.upright ? hand.held ? hand.spot.x : hand.along : hand.line(hand.to); onTargetChanged: if (hand.held) carry() }
    HandSpring { id: atY; moves: true; target: hand.held || hand.upright ? hand.held ? hand.spot.y : hand.along : hand.line(hand.to); onTargetChanged: if (hand.held) carry() }
    Spring { id: offX; moves: true; target: 0 }
    Spring { id: offY; moves: true; target: 0 }
    Spring { id: before; moves: true; target: hand.held ? hand.half : hand.along }
    Spring { id: after; moves: true; target: hand.held ? hand.half : hand.length - hand.along }
    Spring { id: turn; moves: true; target: hand.upright ? 90 : 0 }
    Spring { id: round; moves: true; target: hand.held ? 1 : 0 }

    // There, and the real one too
    readonly property bool still: away && !held && near(before, 6) && near(after, 6) && near(atX, 1.5) && near(atY, 1.5) && near(turn, 0.5) && edit.still
    function near(spring, by) { return Math.abs(spring.value - spring.target) < by; }
    onStillChanged: if (still) settled.restart()
    Timer { id: settled; interval: 1; onTriggered: if (hand.still) Place.settle() }   // the last place is drawn first
    readonly property bool there: still && Place.next === null && Place.bar === to
    onThereChanged: if (there) drawn.restart(); else drawn.stop()
    Timer { id: drawn; interval: 50; onTriggered: Arrange.barAway = false }   // its window has another size now: a few frames to have it drawn

    component Outline: Rectangle {
        property bool on: false
        color: Theme.highlight
        border { width: 1; color: Theme.dimmed }
        opacity: Math.max(0, Math.min(1, lit.value))
        visible: opacity > 0.002
        Spring { id: lit; target: on && hand.held ? 1 : 0 }
    }
    Repeater {
        model: ["top", "bottom", "left", "right"]
        Outline {
            required property string modelData
            readonly property rect at: Place.box(modelData, 0, 0, Place.isUpright(modelData) ? hand.height : hand.width, hand.thick, hand.width, hand.height)
            x: at.x; y: at.y; width: at.width; height: at.height
            on: hand.to === modelData
        }
    }
    Outline {   // the dock, which goes where the bar is
        readonly property bool stands: Place.isUpright(Options.barSide)
        readonly property real deep: Theme.dockIcon + 2 * Theme.dockPadding
        readonly property rect at: Place.box(Options.barSide, ((stands ? hand.height : hand.width) - 6 * deep) / 2, Theme.widgetGap, 6 * deep, deep, hand.width, hand.height)
        x: at.x; y: at.y; width: at.width; height: at.height
        radius: Theme.menuRadius
        on: Arrange.trades && hand.to !== Options.barSide
        Label { anchors.centerIn: parent; rotation: parent.stands ? 90 : 0; text: "Dock"; color: Qt.alpha(Theme.paperPopup, Theme.text.a) }
    }

    Item {
        x: atX.value + offX.value
        y: atY.value + offY.value
        rotation: turn.value
        opacity: Math.max(0, Math.min(1, sight.value))
        Item {
            x: -before.value
            y: -hand.thick / 2
            width: before.value + after.value
            height: hand.thick
            RectangularShadow {
                anchors.fill: parent
                radius: plate.radius
                blur: Theme.shadowReach
                offset.y: Theme.shadowDrop
                color: Qt.alpha("black", Theme.shadowStrength)
                opacity: Math.max(0, Math.min(1, round.value))
            }
            Rectangle {
                id: plate
                anchors.fill: parent
                radius: Theme.tileRadius * Math.max(0, round.value)
                color: BarTone.editPlate(hand.ink)
                border { width: 1; color: Theme.outline }
                Rectangle {   // in the hand it is lighter, or in the dark around the desktop it is lost
                    anchors.fill: parent
                    radius: plate.radius
                    color: Qt.alpha(hand.ink, Theme.highlight.a)
                    border { width: 1; color: Qt.alpha(hand.ink, Theme.dimmed.a) }
                    opacity: Math.max(0, Math.min(1, round.value))
                }
            }
        }
        GripMark { ink: hand.ink; x: -width / 2; y: -height / 2; lit: true; opacity: Math.max(0, Math.min(1, round.value)) }
    }
}
