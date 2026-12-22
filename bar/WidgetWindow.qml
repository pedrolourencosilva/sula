import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// One widget on the desktop: its plate, over the wallpaper and behind every window. The glass is
// painted from the small wallpaper, with no blur of Hyprland's: any redraw down here costs it about 20 ms
// at 4K, so nothing moves by itself, and what is covered does not change.
PanelWindow {
    id: panel
    required property int modelData   // which one of its screen
    readonly property var widget: Widgets.on(screen.name)[modelData] ?? null
    readonly property rect place: widget ? Widgets.place(widget, screen) : Qt.rect(0, 0, 1, 1)
    readonly property bool covered: Arrange.over === screen.name || Dock.hidden(screen, place)   // or by the desktop being edited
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
        onPressed: if (panel.opens) menus.prepare(press, panel.menu)
        onReleased: if (!containsMouse) Menus.abandon()
        onCanceled: Menus.abandon()
        onClicked: if (panel.opens) menus.toggle(press, panel.menu)
    }
    PressSpring { id: push; held: press.pressed && panel.opens; contentSize: panel.place.height }

    WidgetPlate {   // over the press, for its own buttons
        id: plate
        widget: panel.widget
        screen: panel.screen
        place: panel.place
        now: panel.now
        covered: panel.covered
        press: push.factor
    }
    Rectangle {   // over all of it, as a cover hides the plate
        anchors.fill: press
        radius: Theme.menuRadius
        color: Theme.highlight
        opacity: lit.value
        visible: opacity > 0
        Spring { id: lit; target: panel.opens && (press.containsMouse || menus.open) ? 1 : 0 }
    }
}
