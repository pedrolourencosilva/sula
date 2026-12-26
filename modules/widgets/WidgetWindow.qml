import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.state

// One plate on the desktop, of a widget or of some joined: over the wallpaper and behind every window. The glass is
// painted from the small wallpaper, with no blur of Hyprland's: any redraw down here costs it about 20 ms
// at 4K, so nothing moves by itself, and what is covered does not change.
PanelWindow {
    id: panel
    required property string modelData   // its key in WidgetDesktop
    required property var desktop
    readonly property var wanted: desktop.found[modelData] ?? null
    property var plate: null             // another version, or none: this one goes first
    readonly property bool unseen: Arrange.over === screen.name   // the desktop is being edited over it
    onWantedChanged: turn()
    Component.onCompleted: turn()
    function turn() {
        if (wanted && plate && Widgets.same(wanted, plate)) away.target = 0;
        else if (plate === null || unseen) swap();
        else away.target = 1;
    }
    function swap() {
        if (!wanted) { Qt.callLater(desktop.drop, modelData); return; }
        plate = wanted;
        away.target = 0;
    }
    Spring { id: away; onValueChanged: if (target === 1 && value > 0.99) panel.swap() }
    readonly property rect place: plate ? Widgets.box(plate, screen) : Qt.rect(0, 0, 1, 1)
    readonly property bool covered: unseen || Dock.hidden(screen, place)   // or by the desktop being edited
    // The time it shows. Covered, it stays as it was. A window dragged away gives no event: so it looks, once a minute.
    property date now: new Date()
    function tell() { if (covered) Dock.look(); else now = time.date; }
    SystemClock { id: time; precision: SystemClock.Minutes; onDateChanged: panel.tell() }
    onCoveredChanged: tell()
    readonly property real there: Math.max(0, 1 - away.value)
    readonly property int pad: glass.pad   // room for the shadow

    anchors { top: true; left: true }
    margins { left: place.x - pad; top: place.y - pad }
    implicitWidth: place.width + 2 * pad
    implicitHeight: place.height + 2 * pad
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Covered, it takes a new Material or wallpaper in one frame, at the end: under a window that shows what is behind it, each frame down
    // here had Hyprland blur the whole screen again (measured: 494 ms of GPU for one change, 174 with no widgets).
    updatesEnabled: !(covered && (BarTone.turning || GlassPaper.turning))
    mask: Region { x: panel.pad; y: panel.pad; width: panel.place.width; height: panel.place.height }
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "sula-widget"
    FreeUploads { inside: panel.contentItem; running: true }

    ClickGuard {}
    WidgetGlass {
        id: glass
        screen: panel.screen
        place: panel.place
        lines: panel.plate ? Widgets.lines(panel.plate) : []
        opacity: panel.there
        scale: 1 - 0.3 * away.still(0)
    }
    Item {
        x: panel.pad
        y: panel.pad
        width: panel.place.width
        height: panel.place.height
        opacity: panel.there
        scale: glass.scale
        Repeater { model: panel.plate?.members ?? []; WidgetMember { window: panel } }
    }
}
