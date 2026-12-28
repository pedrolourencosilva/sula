import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.modules.edit
import qs.modules.launcher
import qs.modules.menus
import qs.modules.notices
import qs.common.options
import qs.pieces
import qs.services
import qs.modules.settings
import qs.common.state

// The glass strip. The blur comes from a Hyprland layer rule (see README).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property var monitor: Hyprland.monitorFor(screen)

    readonly property bool upright: Place.upright
    anchors { top: Place.bar !== "bottom"; bottom: Place.bar !== "top"; left: Place.bar !== "right"; right: Place.bar !== "left" }
    // Taller than the bar looks. At a scale like 1.8, Hyprland sometimes forgets to draw the
    // last row of pixels of a window: that showed as a line where a menu meets the bar.
    implicitHeight: Theme.barHeight + 8   // only the one across it counts
    implicitWidth: Theme.barHeight + 8
    exclusiveZone: Theme.barHeight
    color: "transparent"
    mask: Region { item: strip }
    StartsUnder { id: starts; screen: bar.screen }
    // Edited, it is over the desktop drawn smaller, which is as large as the screen: so nothing there changes size as the bar changes side
    WlrLayershell.layer: edit.editing || edit.shown > 0 ? WlrLayer.Overlay : starts.layer
    WlrLayershell.namespace: "sula-bar"
    WlrLayershell.keyboardFocus: launcher.writing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Component.onCompleted: {
        Menus.bars = [...Menus.bars, bar];
        ChargeLimit.refresh();   // applies what was chosen
    }
    Component.onDestruction: Menus.bars = Menus.bars.filter(b => b !== bar)

    FreeUploads { inside: strip; running: true }

    MenuHost { id: menuHost; window: bar; notices: noticePopup }
    Component { id: bluetoothCode; BluetoothCode {} }
    function bringCode() {
        const at = Menus.bars.find(b => b.monitor === Hyprland.focusedMonitor) ?? Menus.bars[0];
        if (!BluetoothLink.due || at !== bar) return;
        menuHost.arrive(modules.bluetoothItem?.visible ? modules.bluetoothItem : cover, bluetoothCode);   // not in the bar: from the middle
    }
    Connections {   // a device asks to pair and no menu shows it: it comes out of the Bluetooth icon
        target: BluetoothLink
        function onDueChanged() { if (BluetoothLink.due) Qt.callLater(bar.bringCode); }
        function onAskingChanged() { if (!BluetoothLink.asking && menuHost.passive) menuHost.close(); }
    }
    EditShade { id: edit; screen: bar.modelData; row: modules; held: settings.aside }
    Connections {
        property bool edited: false
        target: Arrange
        function onHeldChanged() { if (Arrange.held !== "") menuHost.close(); }
        function onBarHeldChanged() { if (Arrange.barHeld) menuHost.close(); }
        function onScreenChanged() {   // coming and going: Done is over the catcher of the menus
            if (Arrange.screen === bar.modelData.name || edited) menuHost.close();
            edited = Arrange.screen === bar.modelData.name;
        }
    }
    Connections {   // "Edit bar & widgets" from the menu of a module: its own opens once the desktop is in its place
        target: edit
        function onShownChanged() { if (Arrange.asked && edit.editing && edit.shown > 0.98) modules.openWanted(); }
    }
    Launcher { id: launcher; screen: bar.modelData; window: bar }
    SettingsPanel { id: settings; window: bar; notices: noticePopup; opener: modules.markItem; dark: edit.shown > 0 }
    LevelPopup { id: levelPopup; screen: bar.modelData }
    NoticePopup { id: noticePopup; screen: bar.modelData; menus: [menuHost, settings] }
    // The glass that hangs from the bar now, from left to right.
    readonly property var joins: {
        if (Place.apart >= 1) return [];
        const found = [];
        for (const glass of [menuHost, settings, launcher.strip, launcher, levelPopup, noticePopup]) {   // of two over each other, the first
            if (glass.joined && !found.some(g => g.joinLeft <= glass.joinRight && glass.joinLeft <= g.joinRight)) found.push(glass);
        }
        return found.sort((a, b) => a.joinLeft - b.joinLeft);
    }
    // Qt sometimes drops the redraw when one of those windows appears while nothing else moves
    // in the bar, and the line stayed across the menu. So it is asked for again, a moment later.
    readonly property real bends: joins.reduce((sum, glass) => sum + 1 + glass.joinCorner, 0)
    onBendsChanged: redraw.start()
    Timer { id: redraw; interval: 60; onTriggered: nudge.opacity = 1.5 - nudge.opacity }
    ClickGuard {}
    IdleInhibitor { window: bar; enabled: Awake.on || Awake.playing }

    Rectangle {
        id: strip
        // Another side was chosen: it leaves by its edge and comes in by the new one
        readonly property rect at: Place.box(Place.bar, 0, -(carried.unmoved ? 0 : Place.barOut) * (Theme.barHeight + 1), bar.upright ? bar.height : bar.width, Theme.barHeight, bar.width, bar.height)
        x: at.x; y: at.y; width: at.width; height: at.height
        opacity: carried.seen
        Item {   // the bar dragged to another side (BarInHand)
            id: carried
            readonly property bool away: Arrange.barAway && edit.editing
            property bool unmoved: false   // its own way out and in is not for this screen
            onAwayChanged: if (away) unmoved = true; else settled()
            function settled() { if (!away && Place.still) unmoved = false; }
            Connections { target: Place; function onStillChanged() { carried.settled(); } }
            Spring { id: sight; target: carried.away ? 0 : 1 }
            readonly property real seen: Math.max(away ? 0.0015 : 0, Math.min(1, sight.value))   // away it is drawn all the same: as it comes, it is ready
        }
        MouseArea {   // where no module is
            anchors.fill: parent
            visible: edit.editing   // not `enabled`: turned off it still gives its cursor
            cursorShape: Arrange.barHeld ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point start
            function spot(e) { return modules.onScreen(mapToItem(null, e.x, e.y)); }
            onPressed: e => start = spot(e)
            onPositionChanged: e => {
                if (!pressed) return;
                const at = spot(e);
                if (!Arrange.barHeld && (Math.hypot(at.x - start.x, at.y - start.y) < 6 || Arrange.barAway || !Arrange.liftBar(start))) return;
                Arrange.carryBar(at, bar.screen.width, bar.screen.height);
            }
            onReleased: Arrange.dropBar()
            onCanceled: Arrange.keepBar()
        }
        color: Options.liquid ? "transparent" : Qt.alpha(BarTone.color, BarTone.color.a * Place.plate)
        // Floating, the bar is edited in the dark with the rest: lit, the wallpaper behind it looked like a strip.
        readonly property real shaded: Options.floatingBar ? edit.shown : 0
        Loader {
            anchors.fill: parent
            active: strip.shaded > 0 || Options.floatingBar && (edit.near || edit.editing)
            opacity: Math.max(0.0015, edit.veil)   // as EditDesktop: drawn before it is asked for
            sourceComponent: EditBackdrop {
                screen: bar.modelData
                from: Qt.point(Place.bar === "right" ? screen.width - Theme.barHeight : 0, Place.bar === "bottom" ? screen.height - Theme.barHeight : 0)
            }
        }

        BarLift { id: lift; monitor: bar.monitor; kept: Arrange.editing || launcher.open || menuHost.open || Menus.barHeld === bar.modelData.name }

        Rectangle { id: nudge; color: "transparent" }   // changes only to redraw

        Turned {
            id: lined
            Loader {
                anchors.fill: parent
                active: Options.liquid && Place.plate > 0
                opacity: Place.plate
                sourceComponent: HangGlass {
                    screen: bar.modelData
                    base: Theme.barHeight
                    apart: Place.apart
                    // only its top shows here
                    pieces: bar.joins.slice(0, 3).map(g => Qt.vector4d(g.joinLeft, g.joinRight, Math.max(1, 2 * g.joinCorner), g.joinCorner))
                }
            }

            // The line at its inner edge. Where a menu joins the bar, it bends into the outline of the menu.
            // A number as the model, and not the list: the pieces stay while the glass moves.
            Repeater {
                model: Place.plate <= 0 || Options.liquid ? 0 : bar.joins.length + 1
                Rectangle {
                    required property int index
                    readonly property var before: bar.joins[index - 1] ?? null
                    readonly property var after: bar.joins[index] ?? null
                    x: before ? before.joinRight + before.joinCorner * Place.joint : 0
                    width: Math.max(0, (after ? after.joinLeft - after.joinCorner * Place.joint : lined.width) - x)
                    anchors.bottom: parent.bottom
                    height: 1
                    opacity: Place.plate
                    color: Theme.hairline
                    antialiasing: true   // as soft as the curve
                }
            }
            Repeater {   // and over a menu that leaves it, or comes back
                model: Options.liquid || Place.clear <= 0 ? 0 : bar.joins.length
                Rectangle {
                    required property int index
                    readonly property var glass: bar.joins[index] ?? null
                    x: glass?.joinLeft ?? 0
                    width: (glass?.joinRight ?? 0) - x
                    anchors.bottom: parent.bottom
                    height: 1
                    opacity: Place.plate * Place.clear
                    color: Theme.hairline
                }
            }
            Item {
                anchors.fill: parent
                opacity: Place.plate
                clip: true   // the rest of the curve is drawn by the menu
                Repeater {
                    model: Options.liquid ? 0 : bar.joins.length
                    Item {
                        id: join
                        required property int index
                        readonly property var glass: bar.joins[index] ?? null
                        height: lined.height
                        Bend { x: (join.glass?.joinLeft ?? 0) - size; size: (join.glass?.joinCorner ?? 0) * Place.joint }
                        Bend { x: join.glass?.joinRight ?? 0; size: (join.glass?.joinCorner ?? 0) * Place.joint; from: size; to: 0 }
                    }
                }
            }
        }
        component Bend: Shape {
            id: bend
            property real size: 0
            property real from: 0
            property real to: size
            width: size
            height: Theme.barHeight
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 1
                capStyle: ShapePath.FlatCap   // ends exactly where the line does
                strokeColor: Theme.hairline
                fillColor: "transparent"
                startX: bend.from; startY: bend.height - 0.5
                PathQuad { controlX: bend.to; controlY: bend.height - 0.5; x: bend.to; y: bend.height + bend.size }
            }
        }

        BarHalo { anchors.fill: parent; of: written; strength: typing.active ? typing.opacity : 0 }
        Item {   // as long as the bar, for its shadow
            id: written
            anchors.fill: parent
            Loader {   // the launcher, in the place of the clock
                id: typing
                active: !launcher.floating && (launcher.open || launcher.shown > 0.005)
                x: launcher.joinLeft
                width: Theme.launcherWidth
                height: parent.height
                opacity: Math.max(0, Math.min(1, launcher.shown * 1.6 - 0.6))
                sourceComponent: LauncherField {
                    swapped: launcher.swapped
                    picked: launcher.picked
                    listed: launcher.listed
                    turned: launcher.turned
                    ink: BarTone.barInk
                }
            }
        }

        BarHalo { x: modules.x; y: modules.y; width: modules.width; height: modules.height; of: modules; strength: modules.opacity * (1 - strip.shaded) }
        BarModules {   // every piece of the bar, placed by BarLayout
            id: modules
            shaded: strip.shaded
            width: parent.width
            height: parent.height
            y: bar.upright ? 0 : (Place.bar === "bottom" ? 1 : -1) * lift.still(0) * height
            x: !bar.upright ? 0 : (Place.bar === "right" ? 1 : -1) * lift.still(0) * width
            opacity: Math.max(0, Math.min(1, 1 - 1.5 * lift.value))   // gone before the windows are over it
            screenName: bar.modelData.name
            monitor: bar.monitor
            menus: menuHost
            settingsMenu: settings
            field: launcher
        }

        // Clicking anywhere else on a bar closes the menu. On release and not on press:
        // closing ends the focus grab, and the item under the pointer would lose its click.
        Item {
            id: cover
            anchors.fill: parent
            // The right button: the menu of the module there, or of the bar.
            MouseArea {
                id: right
                property string module
                property point at
                property var tip: null   // the label that was out: off the screen before the glass of the menu takes its picture
                function find(x, y) {
                    const spot = mapToItem(modules, x, y), found = modules.moduleAt(spot.x, spot.y);
                    module = found?.key ?? "";
                    at = found ? found.centre() : modules.onScreen(mapToItem(null, x, y));   // out of the module, as its own menu
                }
                anchors.fill: parent
                enabled: Arrange.screen !== bar.modelData.name && !launcher.open
                visible: Arrange.screen !== bar.modelData.name   // or it gives its cursor over what can be dragged there
                acceptedButtons: Qt.RightButton
                onPressed: e => {
                    find(e.x, e.y);
                    tip = Tips.shown;
                    const job = () => Menus.barPressed(bar.screen, at, module);
                    if (tip) tip.press(job); else job();
                }
                onReleased: if (!containsMouse) letGo()
                onCanceled: letGo()
                function letGo() { tip?.drop(); tip = null; Menus.abandon(); }
                onClicked: {
                    const job = () => Menus.bar(bar.screen, at, module);
                    if (tip) tip.then(job); else job();
                    tip = null;
                }
                Connections {   // the click was on what holds them for another menu
                    target: Menus
                    function onOverBar(ask) {
                        if (ask.screen !== bar.screen || !right.enabled) return;
                        const x = ask.at.x - (Place.bar === "right" ? bar.screen.width - bar.width : 0);
                        const y = ask.at.y - (Place.bar === "bottom" ? bar.screen.height - bar.height : 0);
                        const spot = right.mapFromItem(null, x, y);
                        if (!right.contains(spot)) return;
                        ask.taken = true;
                        right.find(spot.x, spot.y);
                        Menus.bar(bar.screen, right.at, right.module);
                    }
                }
            }
            PointHandler {
                acceptedButtons: right.enabled ? Qt.LeftButton | Qt.MiddleButton : Qt.AllButtons
                property point pressed
                property bool searching: false   // the launcher was open before this click: else it is the click that opened it
                onActiveChanged: {
                    if (Arrange.screen === bar.modelData.name) return;
                    if (active) { pressed = point.pressPosition; searching = Launch.open; return; }
                    // A menu of another screen stays: only clicks on its own screen close it.
                    const host = Menus.host;
                    if (host === Launch && !searching) return;
                    if (host !== menuHost && host !== settings) { if (!("openItem" in (host ?? {})) || host.place && host.window.screen === bar.screen) host?.close(); return; }
                    if (!host.open || (host.passive ?? false)) return;
                    const p = host.openItem.mapFromItem(cover, pressed.x, pressed.y);
                    if (!host.openItem.contains(p)) host.close();
                }
            }
        }
    }
}
