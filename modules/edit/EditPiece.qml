import QtQuick
import qs.common
import qs.common.options
import qs.services
import qs.common.state
import qs.modules.widgets

// A widget on the desktop being edited (EditDesktop): dragged to another place, joined to others, or out of the desktop to take it
// away. A new one comes from its pile in the hand (WidgetPiles).
Item {
    id: piece
    required property var desk   // the EditDesktop it is on
    required property date now
    required property string modelData
    property var widget: null   // the last known: it still shows as it goes
    readonly property var known: desk.widgets[modelData] ?? null
    onKnownChanged: if (known && !turning) widget = known
    property bool turning: false   // into another version: it goes, and comes back as that one
    function turned() {
        if (!turning || !known) return;
        widget = known;
        if (seat) cell = seat.rect;
        for (const spring of [goLeft, goTop, melt]) spring.snap();
        turning = false;
    }
    Component.onCompleted: {
        widget = known;
        cell = seat ? seat.rect : Widgets.place(widget, desk.screen);
        desk.pieces[modelData] = piece;
        goLeft.snap();
        goTop.snap();
        melt.snap();
    }
    Component.onDestruction: delete desk.pieces[modelData]

    readonly property bool isNew: desk.fresh === modelData
    property bool back: false         // new, and let go outside: into its pile
    readonly property var seat: desk.seats[modelData] ?? null
    property rect cell   // the last one: it goes from there
    onSeatChanged: if (seat && !turning) cell = seat.rect
    readonly property bool joined: seat !== null && seat.plate.members.length > 1
    readonly property bool rides: joined && desk.riding === seat.plate.group
    Spring { id: melt; target: piece.joined ? 1 : 0 }   // its own plate gives way to the common one
    readonly property rect home: !back ? cell
        : Qt.rect(desk.from.x + (desk.from.width - cell.width) / 2, desk.from.y + (desk.from.height - cell.height) / 2, cell.width, cell.height)
    property bool held: false
    readonly property bool inHand: held || rides
    onInHandChanged: if (!inHand) { goLeft.letGo(); goTop.letGo(); }
    property bool out: false          // held outside the desktop
    property point tip                // the pointer, held
    property point part: Qt.point(0.5, 0.5)   // and where on it, from 0 to 1
    // Its corner then. Coming from a pile it grows, from the pointer
    readonly property point at: Qt.point(tip.x - width * (0.5 + (part.x - 0.5) * grow.value), tip.y - height * (0.5 + (part.y - 0.5) * grow.value))
    Spring { id: grow; moves: true; target: piece.back ? desk.from.height / piece.height : 1 }
    HandSpring {
        id: goLeft; moves: true
        target: piece.held ? piece.at.x : piece.rides ? desk.rideAt.x + piece.seat.inside.x : piece.home.x
        onTargetChanged: if (piece.held || piece.rides) carry()
    }
    HandSpring {
        id: goTop; moves: true
        target: piece.held ? piece.at.y : piece.rides ? desk.rideAt.y + piece.seat.inside.y : piece.home.y
        onTargetChanged: if (piece.held || piece.rides) carry()
    }
    Spring { id: up; moves: true; target: piece.held || piece.rides ? 1 : 0 }
    Spring {
        id: leaving
        target: piece.known === null || piece.back || piece.turning ? 1 : piece.out && !piece.isNew || piece.rides && desk.rideOut ? 0.4 : 0
        onValueChanged: {
            if (value <= 0.99) return;
            if (piece.back) Qt.callLater(desk.forget, piece.modelData);
            else if (piece.known === null) desk.keys = desk.keys.filter(key => key !== piece.modelData);
            else if (piece.turning) Qt.callLater(piece.turned);
        }
    }

    function lift(on) {   // from a pile, as small as there
        grow.value = desk.from.height / height;
        part = on;
        tip = Qt.point(desk.from.x + on.x * desk.from.width, desk.from.y + on.y * desk.from.height);
        held = true;
        grow.start();
    }
    function carry(p) {
        tip = p;
        if (!held) { held = true; if (!isNew) desk.detach(modelData); }
        out = p.x < 0 || p.y < 0 || p.x > desk.desktop.width || p.y > desk.desktop.height;
        if (out) desk.landing = null;
        else desk.aim(Widgets.sizes[widget.size], at, [modelData]);
    }
    function drop() {
        if (!held) return;
        if (desk.landing) desk.land([modelData]);
        else if (isNew) back = true;
        else if (out) { desk.remove([modelData]); return; }   // it goes where it was let go
        else desk.save();   // no room: where it was, alone
        held = false;
    }

    x: goLeft.value
    y: goTop.value
    parent: held || back || rides || up.value > 0.01 ? desk.air : desk.ground
    width: home.width
    height: home.height
    scale: grow.value * (joined ? 1 : 1 + 0.03 * up.value) * (back ? 1 : 1 - 0.3 * leaving.still(0))
    opacity: Math.max(0, 1 - leaving.value)

    WidgetPlate {
        x: -pad
        y: -pad
        widget: piece.widget
        screen: desk.screen
        place: Qt.rect(piece.x, piece.y, piece.width, piece.height)
        now: piece.now
        joined: piece.joined
        glazed: Math.max(0, Math.min(1, 1 - melt.value))
    }
    MouseArea {   // over its own buttons, which rest meanwhile
        id: hand
        property point grab
        property bool whole: false   // pressed in the middle of its plate
        // As far as the line between two of them: the middle of the plate is there
        readonly property real more: piece.joined ? Theme.widgetGap / 2 : 0
        readonly property rect inside: piece.seat?.inside ?? Qt.rect(0, 0, 0, 0)
        readonly property rect all: piece.joined ? Widgets.box(piece.seat.plate, desk.screen) : Qt.rect(0, 0, 0, 0)
        anchors {
            fill: parent
            leftMargin: inside.x > 0 ? -more : 0
            topMargin: inside.y > 0 ? -more : 0
            rightMargin: inside.x + inside.width < all.width ? -more : 0
            bottomMargin: inside.y + inside.height < all.height ? -more : 0
        }
        visible: piece.known !== null && !piece.turning
        enabled: !piece.isNew   // turned off it still gives its cursor: the pile that holds a new one is no longer under the pointer
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function spot(e) { const p = mapToItem(desk, e.x, e.y); return Qt.point(p.x, p.y); }   // on the screen
        hoverEnabled: true
        cursorShape: piece.held || pressedButtons & Qt.LeftButton ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: e => {
            if (e.button === Qt.RightButton) { if (!piece.held) Menus.desktopPressed(desk.screen, spot(e), piece.known); return; }
            grab = mapToItem(piece, e.x, e.y);
            whole = piece.joined && Widgets.middle(piece.seat.plate, inside.x + grab.x, inside.y + grab.y);
            Arrange.pile = "";
        }
        onClicked: e => { if (e.button === Qt.RightButton && !piece.held) { Arrange.pile = ""; Menus.desktop(desk.screen, spot(e), piece.known); } }
        onPositionChanged: e => {
            if (!(pressedButtons & Qt.LeftButton)) return;
            const p = mapToItem(desk.desktop, e.x, e.y), on = mapToItem(piece, e.x, e.y);
            if (!piece.held && !piece.rides && Math.hypot(on.x - grab.x, on.y - grab.y) < 6) return;
            if (whole) {
                if (!piece.rides) desk.ride(piece.seat.plate, Qt.point(piece.x - inside.x, piece.y - inside.y), piece.mapToItem(desk.desktop, grab.x, grab.y));
                desk.rideTo(p);
                return;
            }
            if (!piece.held) piece.part = Qt.point(grab.x / piece.width, grab.y / piece.height);
            piece.carry(p);
        }
        onReleased: e => { if (e.button === Qt.LeftButton) letGo(); else if (!containsMouse) Menus.abandon(); }
        onCanceled: { letGo(); Menus.abandon(); }
        function letGo() { if (piece.rides) desk.rideEnd(); else piece.drop(); }
    }
    // On the corner, as large as if nothing was smaller: "more", with the menu of the right button, and the cross.
    // Joined, inside its own part of the plate.
    readonly property bool pointed: desk.editing && !held && desk.riding === "" && known !== null && (hand.containsMouse || cross.pointed || dots.pointed)
    Corner {
        id: cross
        path: Icons.close
        onClicked: { Cove.tap(); desk.remove([piece.modelData]); }
    }
    Corner {
        id: dots
        path: Icons.more
        aside: (width + 6) / desk.size
        onClicked: {
            Arrange.pile = "";
            const p = mapToItem(desk, width / 2, height + 8);
            Menus.desktop(desk.screen, Qt.point(p.x, p.y), piece.known);
        }
    }
    component Corner: Rectangle {
        id: corner
        property string path: ""
        property real aside: 0   // to the left of the corner
        readonly property bool pointed: cornerMouse.containsMouse
        signal clicked()
        width: 26
        height: 26
        radius: 13
        anchors { horizontalCenter: parent.right; verticalCenter: parent.top; horizontalCenterOffset: -6 - 18 * melt.value - aside; verticalCenterOffset: 6 + 20 * melt.value }
        scale: push.factor / desk.size * (0.7 + 0.3 * near.still(1))
        opacity: near.value * push.shade
        visible: opacity > 0
        color: desk.mark
        Spring { id: near; target: piece.pointed ? 1 : 0 }
        PressSpring { id: push; held: cornerMouse.pressed; contentSize: Theme.smallIconSize; symbol: corner.path }
        Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: corner.path; color: Options.light ? Theme.paperPopup : Theme.dark }
        MouseArea {
            id: cornerMouse
            anchors { fill: parent; margins: -4 }
            hoverEnabled: true
            onClicked: corner.clicked()
        }
    }
}
