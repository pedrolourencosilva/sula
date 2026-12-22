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
    readonly property bool covered: Dock.hidden(screen, place)
    // The time it shows. Covered, it stays as it was. A window dragged away gives no event: so it looks, once a minute.
    property date now: new Date()
    function tell() { if (covered) Dock.look(); else now = time.date; }
    SystemClock { id: time; precision: SystemClock.Minutes; onDateChanged: panel.tell() }
    onCoveredChanged: tell()
    readonly property int pad: Theme.smallShadowReach + Theme.smallShadowDrop   // room for the shadow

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

    MenuGlass {
        id: plate
        anchors.fill: parent
        screen: panel.screen
        wallpaper: WallpaperFile.pathFor(panel.screen.name)
        windows: false
        low: true
        detached: true
        offset: panel.pad
        across: panel.place.x - panel.pad
        down: panel.place.y - panel.pad
        l: panel.pad
        r: panel.pad + panel.place.width
        b: panel.place.height
        c: Theme.menuRadius
    }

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

    Loader {
        scale: push.factor
        x: panel.pad
        y: panel.pad
        width: panel.place.width
        height: panel.place.height
        active: panel.widget !== null
        sourceComponent: ({ clock, calendar, music, system })[panel.widget?.kind] ?? null
    }
    Rectangle {   // over all of it, as a cover hides the plate
        anchors.fill: press
        radius: Theme.menuRadius
        color: Theme.highlight
        opacity: lit.value
        visible: opacity > 0
        Spring { id: lit; target: panel.opens && (press.containsMouse || menus.open) ? 1 : 0 }
    }
    Component { id: clock; WidgetClock { version: panel.widget?.version ?? ""; wide: panel.widget?.size === "wide"; now: panel.now } }
    Component { id: calendar; WidgetCalendar { version: panel.widget?.version ?? ""; now: panel.now; covered: panel.covered } }
    Component { id: music; WidgetMusic { version: panel.widget?.version ?? ""; large: panel.widget?.size === "large"; covered: panel.covered } }
    Component { id: system; WidgetSystem { version: panel.widget?.version ?? ""; value: panel.widget?.value ?? "cpu"; covered: panel.covered } }
}
