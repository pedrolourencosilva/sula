import QtQuick
import qs.common
import qs.common.state

// Between the bar and the boxes of what is out of it: by it the bar is dragged to another side, also one with no free
// room of its own to take it by.
Item {
    id: grip
    required property bool upright
    required property bool far       // the bar is at the bottom or the right
    required property real edge      // the room there is
    required property var toScreen
    required property var screen
    readonly property real place: far ? (upright ? parent.width : parent.height) - edge : 0
    x: upright ? place : (parent.width - width) / 2
    y: upright ? (parent.height - height) / 2 : place
    width: upright ? edge : Theme.editDoneWidth
    height: upright ? Theme.editDoneWidth : edge

    GripMark { anchors.centerIn: parent; upright: grip.upright; lit: hand.containsMouse || hand.pressed }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point start
        function spot(e) { return grip.toScreen(mapToItem(null, e.x, e.y)); }
        onPressed: e => start = spot(e)
        onPositionChanged: e => {
            if (!pressed) return;
            const at = spot(e);
            if (!Arrange.barHeld && (Math.hypot(at.x - start.x, at.y - start.y) < 6 || Arrange.barAway || !Arrange.liftBar(start))) return;
            Arrange.carryBar(at, grip.screen.width, grip.screen.height);
        }
        onReleased: Arrange.dropBar()
        onCanceled: Arrange.keepBar()
    }
}
