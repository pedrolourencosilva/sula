import QtQuick
import qs.common
import qs.modules.menus
import qs.services
import qs.common.state

// A widget in its plate on the desktop (WidgetWindow): what it shows, and its clicks.
Item {
    id: member
    required property var window     // its WidgetWindow
    required property var modelData
    readonly property var widget: modelData.widget
    readonly property rect at: Widgets.inside(modelData)
    readonly property bool joined: member.window.plate.members.length > 1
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
        onPressed: e => {
            if (e.button === Qt.RightButton) Menus.desktopPressed(member.window.screen, spot(e), member.widget);
            else if (member.opens) { member.choose(); member.chosen.host.prepare(member.chosen.item, member.chosen.content); }
        }
        onReleased: if (!containsMouse) Menus.abandon()
        onCanceled: Menus.abandon()
        onClicked: e => {
            if (e.button === Qt.RightButton) Menus.desktop(member.window.screen, spot(e), member.widget);
            else if (member.opens && member.chosen) member.chosen.host.toggle(member.chosen.item, member.chosen.content);
        }
    }
    PressSpring { id: push; held: press.pressed && press.pressedButtons === Qt.LeftButton && member.opens; contentSize: member.height }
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
