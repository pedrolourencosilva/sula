pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.common
import qs.common.options
import qs.services

// The bar being arranged ("Edit bar & widgets", with the widgets: EditDesktop): on which screen, and what is being dragged. Where the modules
// are is kept by BarLayout; while one is carried, `order` shows where it would go.
Singleton {
    id: arrange

    property string screen: ""        // the one being edited, "" when none is
    readonly property bool editing: screen !== ""
    property var desk: null           // its EditDesktop
    property string pile: ""          // the kind of widget whose versions are spread out
    property string over: ""          // the screen whose real desktop is out of sight, under the one being edited
    property string veiled: ""        // the screen whose windows are out of sight under it: sooner than `over`
    // The screen where "Edit bar & widgets" is offered: Edit is made there, unseen, so that the click only has to move it.
    // Made after the click, it took 280 to 530 ms to start (measured).
    property string near: ""
    function expect(on) { if (on) { apart.stop(); near = on; } }
    function unexpect() { apart.restart(); }
    Timer { id: apart; interval: 600; onTriggered: arrange.near = "" }   // the window of the settings goes first (SettingsGenie)
    property var order: null          // BarLayout as it would be with what is carried put down here
    readonly property var layout: order ?? BarLayout.layout
    property var tight: ({})          // by zone: its long texts are cut to make room
    property int resizing: 0          // pieces changing width: the others follow them, without a spring of their own

    // An option was switched in the right click menu: what it changes in the bar comes and goes as while editing. Long enough for the
    // first reading of the CPU or the graphics, without which they do not show
    property bool tuning: false
    function tune() { tuning = true; tuned.restart(); }
    Timer { id: tuned; interval: 3500; onTriggered: arrange.tuning = false }

    property string held: ""          // being dragged
    property string ghost: ""         // drawn over everything, from the press to where it settles
    property string hovered: ""       // the module under the pointer, which has its plate
    property string selected: ""      // the one whose menu was last opened
    property string wanted: ""        // the one whose menu opens as the editing starts
    property point pointer            // on the screen
    property point grab               // from the pointer to the centre of what is held
    property var shots: ({})          // a picture of each module, as in the bar
    property var slots: ({})          // where the box of each one taken out is, on the screen
    property bool refused: false      // over a zone with no room
    signal refusal()

    readonly property var names: ({
        mark: AppNames.settingsName, search: "Search", workspaces: "Workspaces", appName: "Active app", tray: "Tray", media: "Music", clock: "Clock", weather: "Weather",
        inUse: "Privacy indicator", stats: "System stats", layout: "Keyboard layout", network: "Network", bluetooth: "Bluetooth", sound: "Sound", battery: "Battery",
        notices: "Notifications", control: "Control centre"
    })
    readonly property var keys: Object.keys(names)
    // On top of the right click menu of each
    readonly property var symbols: ({
        mark: Icons.sula, search: Icons.search, workspaces: Icons.apps, appName: Icons.computer, tray: Icons.more, media: Icons.music, clock: Icons.clock, weather: Icons.partlyCloudy,
        inUse: Icons.eye, stats: Icons.speed, layout: Icons.keyboard, network: Icons.globe, bluetooth: Icons.bluetooth, sound: Icons.volumeUp, battery: Icons.battery,
        notices: Icons.bell, control: Icons.widgets
    })
    // What this computer cannot show is not offered among the modules taken out either.
    function usable(key) {
        switch (key) {
        case "inUse": return InUse.available;
        case "layout": return KeyLayout.several;
        case "sound": return AudioDevices.present;
        case "bluetooth": return Bluetooth.defaultAdapter !== null;
        case "battery": return UPower.displayDevice?.isPresent ?? false;
        }
        return true;
    }

    function zoneOf(key, of) { const at = of ?? layout; return BarLayout.zones.find(zone => at[zone].includes(key)); }

    // The settings window goes while the bar is edited and comes back on the same page (a menu takes
    // care of itself, in SettingsPanel).
    property bool window: false
    property var genie: null   // SettingsGenie, while there is a settings window

    function aim() { genie?.prepare(); }     // "Edit bar & widgets" pressed
    function unaim() { genie?.drop(); }      // and let go elsewhere
    // `piece`: the module whose menu opens once it is there
    function ask(on, piece) {
        if (screen !== on) wanted = piece ?? "";
        if (genie && Settings.open) genie.leave(on);
        else start(on);
    }
    // Asked for by name (the search): on this screen, or on the first with a bar if it has none. `piece` with its menu out and
    // `option` lit there; one that is not in the bar has its box lit. `kind`: the widgets of that kind spread out instead.
    property string option: ""
    property string kind: ""
    property string lit: ""
    Timer { id: dim; interval: Theme.settingsFound; onTriggered: { arrange.lit = ""; arrange.option = ""; } }
    function find(piece, option = "", kind = "", on = Hyprland.focusedMonitor?.name) {
        const bar = Menus.bars.find(bar => bar.screen?.name === on) ?? Menus.bars[0];
        if (!bar) return;
        arrange.option = option;
        arrange.kind = kind;
        ask(bar.screen.name, piece);
    }
    readonly property bool asked: wanted !== "" || kind !== ""
    // By the bar, once the desktop is in its place
    function arrived() {
        if (kind !== "") pile = kind;
        kind = "";
        if (wanted !== "" && BarLayout.removed.includes(wanted)) lit = wanted;
        dim.restart();
    }

    // `carried`: the window is the genie's to hide and bring back.
    function start(on, carried) {
        if (!on || on === screen) return;
        if (editing) {   // from one screen to another: what waits for the end goes on waiting
            release();
            keepBar();
            Place.settle();
            barAway = false;
            ghost = "";
            pile = "";
            screen = on;
            return;
        }
        window = Settings.open && !carried;
        if (window) Settings.open = false;
        screen = on;
    }
    function back() { if (barAway) keepBar(); else if (Menus.host?.overEdit && Menus.host.open) Menus.host.close(); else if (pile !== "") pile = ""; else stop(); }   // Escape, or a click on nothing
    function stop() {
        if (!editing) return;
        release();
        keepBar();
        Place.settle();
        barAway = false;
        wanted = "";
        kind = "";
        screen = "";
        ghost = "";
        pile = "";
        if (window) Settings.open = true;
        window = false;
    }

    // --- the bar itself, dragged to another side ---
    // It gathers in the hand (BarInHand), and unrolls along the side it is let go on. The real one is unseen from the press until it
    // is there, on the screen being edited; on the others it goes and comes as when the side is chosen in the settings.
    property bool barHeld: false
    property bool barAway: false        // in the hand, or on its way from it
    property string barTo: ""           // the side it would go to
    property point barFrom              // where it was taken
    readonly property bool trades: Options.dockEnabled && barTo === Options.dockSide   // the dock is there: it goes where the bar was
    function liftBar(at) {
        if (!editing || barAway || held !== "" || ghost !== "" || Place.next || Place.bar !== Options.barSide) return false;
        Place.resting = false;   // just put down, the others may still wait for it
        pile = "";
        wanted = "";
        barFrom = at;
        pointer = at;
        barTo = Place.bar;
        barAway = true;
        barHeld = true;
        return true;
    }
    function carryBar(at, width, height) {
        if (!barHeld) return;
        pointer = at;
        // The nearest side, for the shape of the screen; past the line between two by a little, or it would tremble there
        const far = { top: at.y / height, bottom: 1 - at.y / height, left: at.x / width, right: 1 - at.x / width };
        const near = Object.keys(far).reduce((best, side) => far[side] < far[best] ? side : best);
        if (far[near] < far[barTo] - 0.03) barTo = near;
    }
    function dropBar() {
        if (!barHeld) return;
        barHeld = false;
        const from = Options.barSide;
        if (barTo !== from) Place.next = { bar: barTo, dock: barTo === Options.dockSide ? from : Options.dockSide };   // chosen once it is there (BarInHand)
    }
    function catchBar(at) {   // on its way, before it is there: taken again from where it is
        if (!barAway || barHeld || Place.resting) return false;
        pointer = at;
        barHeld = true;
        Place.next = null;
        return true;
    }
    function keepBar() { if (barHeld) { barTo = Options.barSide; barHeld = false; } }   // back where it was

    function lift(key, centre, at) {
        wanted = "";
        grab = Qt.point(centre.x - at.x, centre.y - at.y);
        pointer = at;
        refused = false;
        order = BarLayout.layout;
        held = key;
        ghost = key;
    }
    function release() {
        if (held === "") return;
        const key = held, zone = zoneOf(key);
        held = "";
        if (refused) {
            order = null;
            refused = false;
            refusal();
            return;
        }
        const index = order[zone].indexOf(key);
        const before = BarLayout.layout;
        if (zoneOf(key, before) !== zone || before[zone].indexOf(key) !== index) BarLayout.move(key, zone, index);
        order = null;
    }
    function remove(key) { BarLayout.remove(key); }

    // Taken out with the bar as it is: it fades, and the others close up, before it goes (Module)
    property string leaving: ""
    function takeAway(key) {
        const before = leaving;
        leaving = key;
        if (before !== "" && before !== key) BarLayout.remove(before);
    }
    function gone(key) {
        if (leaving !== key) return;   // the bar of another screen was first
        BarLayout.remove(key);
        leaving = "";
    }

    Connections {   // its monitor unplugged
        target: Quickshell
        function onScreensChanged() {
            const here = name => Quickshell.screens.some(one => one.name === name);
            if (arrange.editing && !here(arrange.screen)) arrange.stop();
            if (arrange.over !== "" && !here(arrange.over)) arrange.over = "";
            if (arrange.veiled !== "" && !here(arrange.veiled)) arrange.veiled = "";
        }
    }
    Connections {
        target: Launch
        function onOpenChanged() { if (Launch.open) arrange.stop(); }
    }
}
