import QtQuick
import Quickshell.Hyprland
import qs.common
import qs.modules.edit
import qs.modules.menus
import qs.common.options
import qs.common.state

// The modules of the bar, each placed where BarLayout has it: left, centre or right. One of each,
// never made anew when they move.
Item {
    id: modules
    required property string screenName
    required property var monitor
    required property MenuHost menus
    required property var settingsMenu
    required property var field        // the launcher: what is under it fades out of its way

    property real shaded: 0   // how much of the dark of the editing is behind the pieces: their ink goes white with it
    readonly property color ink: shaded > 0 ? BarTone.mix(BarTone.barInk, Theme.paperPopup, shaded) : BarTone.barInk
    readonly property color plate: BarTone.editPlate(ink)
    property Item markItem: null       // the settings menu hangs from it
    property Item bluetoothItem: null  // and what a device that asks to pair shows
    property var sizes: ({})           // the width of each, with the space before it
    property var full: ({})            // the same with nothing cut
    function measure(key, size) {
        sizes = Object.assign({}, sizes, { [key]: size });
        if (size > 0 !== !!present[key]) present = Object.assign({}, present, { [key]: size > 0 });
        if (size > 0 && Arrange.leaving !== key && !Arrange.tight[Arrange.zoneOf(key)]) full = Object.assign({}, full, { [key]: size });
    }
    function total(list) { return list.reduce((sum, key) => sum + (sizes[key] ?? 0), 0); }

    readonly property real length: Place.upright ? height : width
    // A point of the bar's window, on the screen; and how far one there is from the edge of the bar
    function onScreen(at) {
        const window = modules.Window;
        return Qt.point(at.x + (Place.bar === "right" ? Screen.width - window.width : 0), at.y + (Place.bar === "bottom" ? Screen.height - window.height : 0));
    }
    function away(at) { return Place.awayOf(Place.bar, at.x, at.y, Screen.width, Screen.height); }
    // An upright bar is short: what does not fit steps out, names first, and comes back when there is room.
    readonly property var dropped: {
        const out = {};
        if (!Place.upright || Arrange.editing) return out;
        const layout = Arrange.layout;
        let over = 6 + 8 + 2 * 8 + [layout.left, layout.centre, layout.right].reduce((sum, list) => sum + total(list), 0) - length;
        for (const key of ["media", "appName", "weather", "tray", "stats", "layout"]) {
            if (over <= 0) break;
            if (!(sizes[key] > 0) || !layout.left.concat(layout.centre, layout.right).includes(key)) continue;
            out[key] = true;
            over -= sizes[key];
        }
        return out;
    }
    function taken(list) { return list.reduce((sum, key) => sum + (dropped[key] ? 0 : sizes[key] ?? 0), 0); }
    readonly property var positions: {
        const layout = Arrange.layout, found = {};
        const place = (list, from) => { for (const key of list) { found[key] = from; from += dropped[key] ? 0 : sizes[key] ?? 0; } };
        place(layout.left, 6);
        const middle = (length - taken(layout.centre)) / 2;
        // On an upright bar the centre gives way to what is longer at one end
        place(layout.centre, Place.upright ? Math.max(leftEnd + 8, Math.min(rightStart - 8 - taken(layout.centre), middle)) : middle);
        place(layout.right, length - 8 - taken(layout.right));
        return found;
    }
    readonly property real leftEnd: 6 + taken(Arrange.layout.left)
    readonly property real rightStart: length - 8 - taken(Arrange.layout.right)

    // Set as the widths come, not bound to them: a width hangs on its lead, which hangs on these.
    property var present: ({})
    // The same space between any two, whatever the order: what the margins of both leave to fill.
    readonly property var margins: ({ workspaces: 2, appName: 0, tray: 5 })   // the others have 8
    function leadOf(key) {
        const list = Arrange.layout[Arrange.zoneOf(key)] ?? [];
        const before = list.slice(0, Math.max(0, list.indexOf(key))).filter(other => present[other]).pop();
        if (before === undefined) return 0;
        return Math.max(0, 16 - (margins[before] ?? 8) - (margins[key] ?? 8));
    }

    // --- dragging ---

    // A zone has the width the screen leaves it: the music's title and the app's name are cut first,
    // and what still does not fit is refused.
    readonly property var cuts: ({ appName: 110, media: 150 })
    function need(list, cut) {
        return list.reduce((sum, key) => {
            const size = full[key] ?? sizes[key] ?? 40;
            return sum + (cut && cuts[key] ? Math.min(size, cuts[key]) : size);
        }, 0);
    }
    function room(zone, order, cut) {
        if (Place.upright)   // the centre gives way there: what counts is the whole bar
            return length - 6 - 8 - 2 * 8 - ["left", "centre", "right"].reduce((sum, other) => sum + (other === zone ? 0 : need(order[other], cut)), 0);
        if (zone === "centre") return length - 2 * Math.max(need(order.left, cut) + 6, need(order.right, cut) + 8) - 32;
        return (length - need(order.centre, cut)) / 2 - 24;
    }
    function carry(key, at) {
        if (Arrange.held !== key) return;
        Arrange.pointer = at;
        let zone = "";
        const along = Place.alongOf(Place.bar, at.x, at.y), far = away(at);
        if (far < Theme.barHeight + 6) zone = along < length * 0.38 ? "left" : along > length * 0.62 ? "right" : "centre";
        else if (far > Theme.barHeight + 12 && key !== "mark") zone = "removed";
        if (zone === "") return;
        const next = {};
        for (const name of BarLayout.zones) next[name] = Arrange.order[name].filter(other => other !== key);
        let index = next[zone].length;
        if (zone !== "removed") index = next[zone].filter(other => along > (positions[other] ?? 0) + (sizes[other] ?? 0) / 2).length;
        next[zone].splice(index, 0, key);
        Arrange.refused = zone !== "removed" && Arrange.zoneOf(key, BarLayout.layout) !== zone
            && need(next[zone], true) > room(zone, next, true);
        if (Arrange.refused || JSON.stringify(next) === JSON.stringify(Arrange.order)) return;
        Arrange.order = next;
        const tight = {};
        for (const name of ["left", "centre", "right"]) tight[name] = need(next[name], false) > room(name, next, true);
        if (JSON.stringify(tight) !== JSON.stringify(Arrange.tight)) Arrange.tight = tight;
    }

    // --- the menu of a piece ---

    // Two of the same, taken in turns: from one piece to another the menu fades as between two menus.
    Component { id: menuA; ModuleMenu { onRemoved: modules.takeOut(key) } }
    Component { id: menuB; ModuleMenu { onRemoved: modules.takeOut(key) } }
    property bool other: false
    function openMenu(key, item) {
        if (key === "mark" && !ModuleOptions.items.mark.length) return;   // it stays in the bar, with nothing to set
        if (menus.openItem !== item && menus.open) other = !other;
        Arrange.selected = key;
        menus.toggle(item, other ? menuB : menuA);
    }
    // Asked for with a right click: once the desktop is in its place, as both at once lose frames.
    function openWanted() {
        const key = Arrange.wanted;
        Arrange.arrived();
        Arrange.wanted = "";
        const module = key !== "" && Arrange.screen === screenName ? moduleOf(key) : null;
        if (module?.size > 0) openMenu(key, module.held);
    }

    // --- right click ---

    function moduleOf(key) {
        for (let i = 0; i < all.count; i++) if (all.itemAt(i)?.key === key) return all.itemAt(i);
        return null;
    }
    function moduleAt(x, y) {   // the module at a point of the bar, or null
        for (let i = 0; i < all.count; i++) {
            const module = all.itemAt(i);
            if (module && !module.out && module.size > 0 && module.contains(module.mapFromItem(modules, x, y))) return module;
        }
        return null;
    }
    // It flies to its box as when dropped there: a picture of it takes over, then it leaves.
    function takeOut(key) {
        const module = menus.openItem?.parent;
        menus.close();
        if (!module) { Arrange.remove(key); return; }
        module.grab(() => {
            Arrange.pointer = module.centre();
            Arrange.ghost = key;
            Qt.callLater(() => Arrange.remove(key));
        });
    }

    // --- the pieces ---

    readonly property var pieces: ({
        mark: mark, search: search, workspaces: workspaces, appName: appName, tray: tray, media: media, clock: clock, weather: weather,
        inUse: inUse, stats: stats, layout: layout, network: network, bluetooth: bluetooth, sound: sound, battery: battery,
        notices: notices, control: control
    })
    Repeater {
        id: all
        model: Arrange.keys
        Module {
            required property string modelData
            readonly property real centreFade: modules.field.floating ? 1 : Math.max(0, Math.min(1, 1 - modules.field.shown * 1.6))
            readonly property bool under: zone === "centre"
                || (zone === "left" && modules.leftEnd > modules.field.joinLeft)
                || (zone === "right" && modules.rightStart < modules.field.joinRight)
            key: modelData
            row: modules
            piece: modules.pieces[modelData]
            lead: modules.leadOf(modelData)
            at: modules.positions[modelData] ?? at
            readonly property bool out: !!modules.dropped[modelData]   // not `visible`: its size would go with it
            enabled: !out && (zone !== "centre" || !modules.field.writing)
            // What is carried is drawn elsewhere; it stays here, unseen, or it would lose the pointer.
            opacity: out ? 0 : editable && Arrange.ghost === key && Arrange.shots[key] !== undefined ? 0 : (under ? centreFade : 1) * (1 - leave)
        }
    }

    Component {
        id: mark
        BarItem {
            id: markItem
            Component.onCompleted: modules.markItem = markItem
            lead: Component { MarkSymbol { color: markItem.color } }
            active: modules.settingsMenu.open || Settings.open
            onLeftPressed: modules.settingsMenu.prepare()
            onPointedChanged: if (!pointed) modules.settingsMenu.unexpect()
            Timer { running: markItem.pointed && !markItem.active; interval: 120; onTriggered: modules.settingsMenu.expect() }   // resting there, not passing
            onLeftClicked: modules.settingsMenu.toggle()
            Connections {
                target: Menus
                function onAsked(name) { if (name === "settings" && Hyprland.focusedMonitor === modules.monitor) modules.settingsMenu.call(); }
            }
        }
    }
    Component {
        id: search
        BarItem {
            icon: Icons.search
            active: Launch.mode === "apps" && Launch.screenName === modules.screenName
            onLeftClicked: Launch.toggle(modules.screenName)
        }
    }
    Component { id: workspaces; Workspaces { monitor: modules.monitor } }
    Component {
        id: appName
        AppName {
            monitor: modules.monitor
            limit: Place.upright || Arrange.tight[Arrange.zoneOf("appName")] ? modules.cuts.appName - 16 : 320
        }
    }
    Component { id: tray; Tray { menus: modules.menus } }
    Component { id: media; Media { menus: modules.menus; tight: !!Arrange.tight[Arrange.zoneOf("media")] } }
    Component { id: clock; Clock { menus: modules.menus } }
    Component { id: weather; WeatherItem { menus: modules.menus } }
    Component { id: inUse; InUseItem { menus: modules.menus } }
    Component { id: stats; SystemStats { menus: modules.menus } }
    Component { id: layout; LayoutItem { menus: modules.menus } }
    Component { id: network; NetworkItem { menus: modules.menus } }
    Component { id: bluetooth; BluetoothItem { id: radio; menus: modules.menus; Component.onCompleted: modules.bluetoothItem = radio } }
    Component { id: sound; SoundItem { menus: modules.menus } }
    Component { id: battery; BatteryItem { menus: modules.menus } }
    Component { id: notices; NoticeItem { menus: modules.menus } }
    Component { id: control; ControlItem { menus: modules.menus } }
}
