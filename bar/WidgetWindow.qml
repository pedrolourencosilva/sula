import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// One widget on the desktop: its plate, over the wallpaper and behind every window. The glass is
// painted from the small wallpaper, with no blur of Hyprland's: any redraw down here costs it about 20 ms
// at 4K, so nothing moves by itself, and what is covered does not change.
PanelWindow {
    id: panel
    required property string modelData   // its key in WidgetDesktop
    required property var desktop
    readonly property var wanted: desktop.found[modelData] ?? null
    property var widget: null            // another version, or none: this one goes first
    readonly property bool unseen: Arrange.over === screen.name   // the desktop is being edited over it
    onWantedChanged: turn()
    Component.onCompleted: turn()
    function turn() {
        if (wanted && widget && Widgets.same(wanted, widget)) away.target = 0;
        else if (widget === null || unseen) swap();
        else away.target = 1;
    }
    function swap() {
        if (!wanted) { Qt.callLater(desktop.drop, modelData); return; }
        widget = wanted;
        away.target = 0;
    }
    Spring { id: away; onValueChanged: if (target === 1 && value > 0.99) panel.swap() }
    readonly property rect place: widget ? Widgets.place(widget, screen) : Qt.rect(0, 0, 1, 1)
    readonly property bool covered: unseen || Dock.hidden(screen, place)   // or by the desktop being edited
    // The time it shows. Covered, it stays as it was. A window dragged away gives no event: so it looks, once a minute.
    property date now: new Date()
    function tell() { if (covered) Dock.look(); else now = time.date; }
    SystemClock { id: time; precision: SystemClock.Minutes; onDateChanged: panel.tell() }
    onCoveredChanged: tell()
    readonly property int pad: plate.pad   // room for the shadow

    anchors { top: true; left: true }
    margins { left: place.x - pad; top: place.y - pad }
    implicitWidth: place.width + 2 * pad
    implicitHeight: place.height + 2 * pad
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: press }
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "sula-widget"
    FreeUploads { inside: plate; running: true }

    // A click opens the menu of the bar about the same, out of the widget
    readonly property Component menu: ({ clock: calendarMenu, calendar: calendarMenu, music: mediaMenu, system: systemMenu })[widget?.kind] ?? null
    readonly property bool opens: menu !== null && (widget?.kind !== "music" || (Players.current?.trackTitle ?? "") !== "")
    onOpensChanged: if (!opens) menus.close()
    Component { id: calendarMenu; CalendarMenu {} }
    Component { id: mediaMenu; MediaMenu { player: Players.current } }
    Component { id: systemMenu; SystemMenu {} }
    MenuHost { id: menus; window: panel; place: panel.place }
    ClickGuard {}
    MouseArea {
        id: press
        x: panel.pad
        y: panel.pad
        width: panel.place.width
        height: panel.place.height
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: e => { if (panel.opens && e.button === Qt.LeftButton) menus.prepare(press, panel.menu); }
        onReleased: if (!containsMouse) Menus.abandon()
        onCanceled: Menus.abandon()
        onClicked: e => {
            if (e.button === Qt.RightButton) Menus.desktop(panel.screen, Qt.point(panel.place.x + e.x, panel.place.y + e.y), panel.widget);
            else if (panel.opens) menus.toggle(press, panel.menu);
        }
    }
    PressSpring { id: push; held: press.pressed && press.pressedButtons === Qt.LeftButton && panel.opens; contentSize: panel.place.height }

    WidgetPlate {   // over the press, for its own buttons
        id: plate
        widget: panel.widget
        screen: panel.screen
        place: panel.place
        now: panel.now
        covered: panel.covered
        press: push.factor
        opacity: Math.max(0, 1 - away.value)
        scale: 1 - 0.3 * away.value
    }
    Rectangle {   // over all of it, as a cover hides the plate
        anchors.fill: press
        radius: Theme.menuRadius
        color: Theme.highlight
        opacity: lit.value * plate.opacity
        scale: plate.scale
        visible: opacity > 0
        Spring { id: lit; target: panel.opens && (press.containsMouse || menus.open) ? 1 : 0 }
    }
}
