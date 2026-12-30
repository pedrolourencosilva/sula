import QtQuick
import qs.common
import qs.modules.menus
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
    opacity: window.lifted && !kept ? 0 : 1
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
        readonly property int more: Theme.widgetGap / 2
        readonly property bool toLeft: member.modelData.x > 0
        readonly property bool toRight: member.modelData.x + member.modelData.width < member.window.plate.columns
        readonly property bool toTop: member.modelData.y > 0
        readonly property bool toBottom: member.modelData.y + member.modelData.height < member.window.plate.rows
        anchors { fill: parent; leftMargin: toLeft ? -more : 0; rightMargin: toRight ? -more : 0; topMargin: toTop ? -more : 0; bottomMargin: toBottom ? -more : 0 }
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
                if (!hand.lift(member.window.modelData, member.widget, whole, from, member.window.now)) return;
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
    PressSpring { id: push; held: press.pressed && press.pressedButtons === Qt.LeftButton && !press.dragged && member.opens; contentSize: member.height }
    WidgetFace {   // over the press, for its own buttons
        anchors.fill: parent
        scale: push.factor
        opacity: push.shade
        widget: member.widget
        now: member.window.now
        covered: member.window.covered
        joined: member.joined
    }
    Rectangle {   // over all of it, as a cover hides the plate
        anchors.fill: press
        topLeftRadius: press.toLeft || press.toTop ? 0 : Theme.menuRadius
        topRightRadius: press.toRight || press.toTop ? 0 : Theme.menuRadius
        bottomLeftRadius: press.toLeft || press.toBottom ? 0 : Theme.menuRadius
        bottomRightRadius: press.toRight || press.toBottom ? 0 : Theme.menuRadius
        color: Theme.highlight
        opacity: lit.value
        visible: opacity > 0
        QuickSpring { id: lit; quick: true; target: member.opens && (press.containsMouse || menus.open) ? 1 : 0 }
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
