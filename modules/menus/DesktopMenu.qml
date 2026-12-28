import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.common.state

// The right click menu of the desktop: of a widget (its other versions, "Remove"), of the bar or one of its modules, or
// of the wallpaper, which is another process and asks from there. On the screen being edited, only of its widgets, as they
// are there (EditDesktop). Nothing exists while closed.
Scope {
    id: host
    property var screen: null
    property point at
    property var widget: null
    property var desk: null       // the EditDesktop it is on
    readonly property bool overEdit: desk !== null   // over its boxes and "Done", as in MenuHost
    property var module: null     // of the bar: its key, "" for the bar itself; null when it is not there
    property bool open: false
    readonly property string holds: (open || showing) && module !== null ? screen?.name ?? "" : ""
    onHoldsChanged: Menus.barHeld = holds
    property bool coming: false   // made as the button goes down and unseen until it is let go, as in MenuHost
    readonly property var about: widget ? Widgets.catalog.find(kind => kind.kind === widget.kind) : null
    property bool showing: false   // until it has faded
    property var turns: ({})   // by name: the widgets of the screen with it changed
    property var without: []   // and without it

    // What the piece of the bar has to set, here too
    readonly property var options: module ? ModuleOptions.items[module] ?? [] : []

    property var showNext: null   // the menu's own `next`, while there is one
    property bool turning: false  // that one is closing for another: the window stays
    function ask(screen, at, widget, module = null, now = false) {
        if (showNext && (open || showing || turning) && !now) {
            turning = true;
            showNext(() => { host.ask(screen, at, widget, module, true); host.turning = false; });
            return;
        }
        const made = coming && host.screen === screen;
        if (made || find(screen, at, widget, module)) {
            open = true;
            Menus.abandon();   // after open, which keeps it
            Menus.opened(host);
        }
    }
    function prepare(screen, at, widget, module = null) {
        if (open || showing || !find(screen, at, widget, module)) return;   // one is still going away
        coming = true;
        Menus.coming = host;
    }
    function abandon() { coming = false; }
    function find(screen, at, widget, module) {   // what there is to offer
        const desk = Arrange.screen === screen.name ? Arrange.desk : null;
        if (Arrange.screen === screen.name && !(desk && widget)) return false;
        const kind = widget ? Widgets.catalog.find(kind => kind.kind === widget.kind) : null, found = {};
        const list = desk ? desk.list() : Widgets.shown(screen), index = list.findIndex(other => Widgets.same(other, widget));
        if (widget && index < 0) return false;
        for (const one of kind?.versions ?? []) {
            const next = Widgets.isLook(widget, one) ? null : Widgets.turned(list, index, one, screen);
            if (next) found[one.name] = next;
        }
        host.screen = screen;
        host.at = at;
        host.widget = widget;
        host.desk = desk;
        host.module = module;
        without = widget ? Widgets.loosen(list, index).filter((other, i) => i !== index) : [];
        turns = found;
        return true;
    }
    function close() { open = false; }
    function choose(command) {
        if (desk) {
            if (turns[command]) desk.change(widget, turns[command]);
            else if (command === "Remove") desk.discard(widget);
        }
        else if (turns[command]) Widgets.put(screen.name, turns[command]);
        else if (command === "Remove" && module) Arrange.takeAway(module);
        else if (command === "Remove") Widgets.put(screen.name, without);
        else if (command === "Change wallpaper") Wallpapers.toggle();
        else if (command === "Search") Launch.toggle(screen.name);
        else Arrange.ask(screen.name, module ?? "");
    }

    Connections {
        target: Menus
        function onDesktop(screen, at, widget) { host.ask(screen, at, widget); }
        function onBar(screen, at, module) { host.ask(screen, at, null, module); }
        function onBarPressed(screen, at, module) { host.prepare(screen, at, null, module); }
        function onOverDesktop(ask) {   // the click did not get there: which of the widgets it was on, or none
            const at = Qt.rect(ask.at.x, ask.at.y, 1, 1), screen = ask.screen;
            if (Arrange.screen === screen.name) {
                const widget = Arrange.desk?.widgetAt(ask.at) ?? null;
                if (widget) host.ask(screen, ask.at, widget);
                return;
            }
            const holds = box => at.x >= box.x && at.x < box.x + box.width && at.y >= box.y && at.y < box.y + box.height;
            const bar = Place.box(Place.bar, 0, 0, Place.upright ? screen.height : screen.width, Theme.barHeight, screen.width, screen.height);
            if (Dock.over(screen, at) || Place.edge(screen) > 0 && holds(bar)) return;
            for (const plate of Widgets.plates(Widgets.shown(screen))) {
                const box = Widgets.box(plate, screen);
                if (!holds(box)) continue;
                const near = member => {   // how far from it the click was
                    const p = Widgets.inside(member), x = box.x + p.x, y = box.y + p.y;
                    return Math.hypot(Math.max(0, x - at.x, at.x - x - p.width), Math.max(0, y - at.y, at.y - y - p.height));
                };
                host.ask(screen, ask.at, plate.members.reduce((best, member) => near(member) < near(best) ? member : best).widget);
                return;
            }
            host.ask(screen, ask.at, null);
        }
        function onLeft(screenName) { if (screenName === host.screen?.name) host.close(); }
        function onDesktopPressed(screen, at, widget) { host.prepare(screen, at, widget); }
    }
    // The wallpaper says what the right button does over it: "press" or "click" with a screen and a point, or "leave".
    // "fade" with a path, when that wallpaper starts to come in,
    // and "still" with it, when that wallpaper has faded in.
    SocketServer {
        active: true
        path: Quickshell.env("SULA_DESKTOP_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/sula-desktop.sock"
        handler: Socket {
            parser: SplitParser {
                onRead: text => {
                    if (text.startsWith("fade ")) { GlassPaper.begin(text.slice(5)); return; }
                    if (text.startsWith("still ")) { GlassPaper.begin(text.slice(6)); BarTone.settled(text.slice(6)); FirstUse.heard = true; return; }
                    const [what, x, y, ...name] = text.split(" ");
                    const on = Quickshell.screens.find(one => one.name === name.join(" ")), at = Qt.point(Number(x), Number(y));
                    if (what === "leave") Menus.abandon();
                    else if (on && what === "press") host.prepare(on, at, null);
                    else if (on && what === "click") host.ask(on, at, null);
                }
            }
        }
    }
    Connections { target: Arrange; function onScreenChanged() { if (host.desk || host.screen?.name === Arrange.screen) host.close(); } }   // the desktop it is on comes or goes
    Connections { target: Quickshell; function onScreensChanged() { if (host.open && !Quickshell.screens.includes(host.screen)) host.close(); } }   // unplugged
    IpcHandler {
        target: "desktop"
        function menu(screen: string, x: real, y: real): void {
            const on = Quickshell.screens.find(one => one.name === screen);
            if (on) host.ask(on, Qt.point(x, y), null);
        }
    }

    LazyLoader {
        active: host.open || host.coming || host.showing || host.turning
        PanelWindow {   // a press anywhere else closes it, and with the right button opens the one of what is there
            id: panel
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: host.overEdit ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.namespace: "sula-catcher"
            mask: Region { item: host.open ? area : null }
            onBackingWindowVisibleChanged: follow()
            Connections { target: host; function onTurnsChanged() { panel.follow(); } }
            Connections { target: host; function onOpenChanged() { if (host.open) panel.follow(); else menu.open = false; } }
            Connections { target: host; function onComingChanged() { if (!host.coming) menu.coming = false; } }
            function follow() {
                if (!backingWindowVisible) return;
                if (host.open) menu.show(host.at.x, host.at.y);
                else if (host.coming) menu.prepare(host.at.x, host.at.y);
            }

            ClickGuard {}
            MouseArea { id: area; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: e => {
                const screen = panel.screen;
                host.close();
                if (e.button === Qt.RightButton) Menus.again(screen, Qt.point(e.x, e.y));
            } }
            WlrLayershell.keyboardFocus: host.open && menu.there ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None   // once it is still (as MenuHost)
            MenuShortcuts { on: host.open; onPressed: name => menu.take(name) }
            ContextMenu {
                id: menu
                area: panel.contentItem
                side: host.module !== null ? Place.bar : "top"
                centred: !!host.module   // on the module
                title: host.module ? Arrange.names[host.module] : host.module === "" ? "Bar" : host.about?.name ?? "Desktop"
                symbol: host.module ? Arrange.symbols[host.module] : host.module === "" ? Icons.more : host.about?.symbol ?? Icons.computer
                note: host.about?.versions.find(one => Widgets.isLook(host.widget, one))?.name ?? ""
                symbols: {
                    const all = {};
                    for (const one of host.about?.versions ?? []) all[one.name] = ({ small: Icons.plateSmall, wide: Icons.plateWide, large: Icons.plateLarge })[one.size];
                    for (const one of host.options) all[one.name] = one.icon;
                    return all;
                }
                switches: {
                    const all = {};
                    for (const one of host.options) if (!one.under) all[one.name] = { on: () => ModuleOptions.isOn(one.option), set: on => { Arrange.tune(); return ModuleOptions.set(one.option, on); } };
                    return all;
                }
                counts: {
                    const all = {};
                    for (const one of host.options) if (one.under) all[one.name] = { value: () => ModuleOptions[one.option], there: () => ModuleOptions.isOn(one.under), least: one.least, most: one.most,
                        set: value => ModuleOptions.set(one.option, value) };
                    return all;
                }
                notes: ({ "Search": Shortcuts.keysOf("launcher") })
                commands: {
                    const edit = !host.desk && Menus.bars.some(bar => bar.screen?.name === host.screen?.name) ? ["Edit bar & widgets"] : [];   // it is done from the bar
                    if (host.module !== null) return host.module && host.module !== "mark"
                        ? [...host.options.map(one => one.name), ...(host.options.length ? [""] : []), ...edit, "Remove"] : ["Search", "", ...edit];
                    if (!host.widget) return ["Search", "", ...edit, "Change wallpaper"];
                    const versions = Object.keys(host.turns);
                    return [...versions, ...(versions.length ? [""] : []), ...edit, "Remove"];
                }
                onChosen: command => host.choose(command)
                onThereChanged: if (there && commands.includes("Edit bar & widgets")) Arrange.expect(host.screen.name); else Arrange.unexpect()
                Component.onDestruction: { Arrange.unexpect(); host.showNext = null; }
                onOpenChanged: if (!open) host.close()
                Component.onCompleted: host.showNext = next
                onVisibleChanged: Qt.callLater(() => host.showing = menu?.visible ?? false)
            }
        }
    }
}
