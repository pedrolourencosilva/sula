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
    // Something of it is in the hand: what stays shows as it will be
    readonly property bool lifted: desktop.hand.drawn && !desktop.hand.placed && desktop.hand.source === modelData
    readonly property var rest: lifted ? desktop.hand.rest : []
    // Or it is on its way here: it takes the pointer already, but shows only once it is in its place
    readonly property bool lands: desktop.hand.busy && !desktop.hand.held && (plate?.members.some(m => desktop.hand.isHeld(m.widget)) ?? false)
    Connections {   // new: drawn, the old ones may go (WidgetDesktop.settle)
        target: panel.desktop.coming.includes(panel.modelData) ? face.Window.window : null
        property int swaps: 0
        function onFrameSwapped() { if (++swaps > 1) panel.desktop.seen(panel.modelData); else face.Window.window.update(); }
    }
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
    // Hyprland keeps the pointer with what was pressed only while something has the keyboard: on an empty desktop it let go of a
    // widget as soon as the pointer left the plate. So there a widget takes it, from the moment the pointer comes: asked for at the
    // press, a quick hand was out before. Not `Exclusive`, nor before the pointer comes: taking it lets go of any button.
    readonly property bool alone: !ToplevelManager.activeToplevel
    onAloneChanged: if (!alone) pointed = false
    property bool pointed: false
    WlrLayershell.keyboardFocus: alone && pointed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    FreeUploads { inside: panel.contentItem; running: true }

    ClickGuard {}
    WidgetGlass {
        id: glass
        screen: panel.screen
        x: place.x - panel.place.x
        y: place.y - panel.place.y
        place: panel.rest[0]?.place ?? panel.place
        lines: panel.rest[0]?.lines ?? (panel.plate ? Widgets.lines(panel.plate) : [])
        opacity: panel.lifted && !panel.rest.length || panel.lands && !panel.desktop.hand.placed && panel.plate.members.every(m => panel.desktop.hand.isHeld(m.widget)) ? 0 : panel.there
        scale: 1 - 0.3 * away.still(0)
    }
    Repeater {   // apart, those that stay may be more than one
        model: panel.rest.slice(1)
        WidgetGlass {
            required property var modelData
            x: place.x - panel.place.x
            y: place.y - panel.place.y
            screen: panel.screen
            place: modelData.place
            lines: modelData.lines
        }
    }
    Item {
        id: face
        x: panel.pad
        y: panel.pad
        width: panel.place.width
        height: panel.place.height
        opacity: panel.there
        scale: glass.scale
        Repeater { model: panel.plate?.members ?? []; WidgetMember { window: panel } }
    }
}
