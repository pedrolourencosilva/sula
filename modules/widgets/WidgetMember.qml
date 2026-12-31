import QtQuick
import qs.common
import qs.modules.menus
import qs.pieces
import qs.services
import qs.common.state

// A widget in its plate on the desktop (WidgetWindow): what it shows, its clicks, and dragging it (WidgetHand).
Item {
    id: member
    required property var window     // its WidgetWindow
    required property var modelData
    readonly property var widget: modelData.widget
    readonly property rect at: Widgets.inside(modelData)
    readonly property var kept: window.rest.find(plate => plate.members.some(one => Widgets.same(one, widget))) ?? null   // where it stays, as others leave
    readonly property bool joined: (kept ?? window.plate).members.length > 1
    readonly property bool lands: window.lands && window.desktop.hand.isHeld(widget)   // still on its way here
    opacity: window.lifted && !kept || lands && !window.desktop.hand.placed ? 0 : 1
    x: at.x
    y: at.y
    width: at.width
    height: at.height

    // A click opens the menu about the same, in the bar; out of the plate when the bar has no such item
    readonly property Component menu: ({ clock: calendarMenu, calendar: calendarMenu, music: mediaMenu, system: systemMenu, weather: weatherMenu })[widget.kind] ?? null
    readonly property bool opens: menu !== null && (widget.kind !== "music" || (Players.current?.trackTitle ?? "") !== "")
    onOpensChanged: if (!opens) menus.close()
    readonly property string named: ({ clock: "calendar", calendar: "calendar", music: "media", system: "system", weather: "weather" })[widget.kind] ?? ""
    property var chosen: null   // as the button goes down
    function choose() { chosen = Menus.seek(named, window.screen) ?? { host: menus, item: press, content: menu }; }
    MenuHost { id: menus; window: member.window; place: Qt.rect(member.window.place.x + member.x, member.window.place.y, member.width, member.window.place.height) }
    MouseArea {   // as far as the line between two of them
        id: press
        anchors.fill: light
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function spot(e) {   // on the screen
            const p = mapToItem(member.window.contentItem, e.x, e.y);
            return Qt.point(member.window.place.x + p.x - member.window.pad, member.window.place.y + p.y - member.window.pad);
        }
        // Dragged by its outer part it goes alone; by the middle of the plate, all of it
        readonly property var hand: member.window.desktop.hand
        property point from
        property bool dragged: false
        onContainsMouseChanged: if (containsMouse) member.window.pointed = true
        cursorShape: dragged && hand.held ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onPositionChanged: e => {
            if (!(pressedButtons & Qt.LeftButton)) return;
            const p = spot(e);
            if (!dragged) {
                if (Math.hypot(p.x - from.x, p.y - from.y) < 6) return;   // as in Edit
                const place = member.window.place, whole = Widgets.middle(member.window.plate, from.x - place.x, from.y - place.y);
                if (!hand.lift(member.window.modelData, member.widget, whole, from, member.window.now, member.opens)) return;
                dragged = true;
                Menus.abandon();
            }
            hand.move(p);
        }
        onPressed: e => {
            if (e.button === Qt.LeftButton) { from = spot(e); dragged = false; }
            if (e.button === Qt.RightButton) Menus.desktopPressed(member.window.screen, spot(e), member.widget);
            else if (member.opens) { member.choose(); member.chosen.host.prepare(member.chosen.item, member.chosen.content); }
        }
        onReleased: e => { if (dragged && e.button === Qt.LeftButton) hand.drop(); else if (!containsMouse) Menus.abandon(); }
        onCanceled: { if (dragged) hand.cancel(); Menus.abandon(); }
        onClicked: e => {
            if (dragged) return;
            if (e.button === Qt.RightButton) Menus.desktop(member.window.screen, spot(e), member.widget);
            else if (member.opens && member.chosen) member.chosen.host.toggle(member.chosen.item, member.chosen.content);
        }
    }
    Connections {   // the click did not get here: a menu was open
        target: Menus
        function onOverWidget(ask) {
            if (ask.host || ask.screen !== member.window.screen || !member.opens || Arrange.screen === ask.screen.name) return;
            const place = member.window.place, pad = member.window.pad;
            const p = press.mapFromItem(member.window.contentItem, ask.at.x - place.x + pad, ask.at.y - place.y + pad);
            if (!press.contains(p) || Dock.over(ask.screen, Qt.rect(ask.at.x, ask.at.y, 1, 1))) return;   // or on a window over it
            let at = press.mapToItem(face, p.x, p.y);
            for (let item = face; item; ) {   // on a button of its own it only closes the menu
                if (item instanceof IconButton) return;
                const inner = item.childAt(at.x, at.y);
                if (inner) at = item.mapToItem(inner, at.x, at.y);
                item = inner;
            }
            member.choose();
            ask.host = member.chosen.host;
            member.chosen.host.toggle(member.chosen.item, member.chosen.content);
        }
    }
    PressSpring { id: push; held: press.pressed && press.pressedButtons === Qt.LeftButton && !press.dragged && member.opens; contentSize: member.height }
    WidgetFace {   // over the press, for its own buttons
        id: face
        anchors.fill: parent
        scale: push.factor
        opacity: push.shade
        widget: member.widget
        now: member.window.now
        covered: member.window.covered
        joined: member.joined
    }
    WidgetLight {
        id: light
        plate: member.window.plate
        part: member.modelData
        // Just let go under the pointer, it is lit already in the hand
        on: member.opens && (press.containsMouse || menus.open || member.lands && member.window.desktop.hand.over(member.at, member.window.place))
    }
    Component { id: calendarMenu; CalendarMenu {} }
    Component { id: mediaMenu; MediaMenu { player: Players.current } }
    Component { id: systemMenu; SystemMenu {} }
    Component { id: weatherMenu; WeatherMenu {} }
    Loader {   // in sight, it has the weather asked for
        active: member.widget.kind === "weather" && !member.window.covered
        sourceComponent: QtObject {
            Component.onCompleted: Weather.widgets++
            Component.onDestruction: Weather.widgets--
        }
    }
}
