import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common

// The right click menu of the desktop: of a widget (its other versions, "Remove") or of the wallpaper, which
// is another process and asks from there. Nothing exists while closed.
Scope {
    id: host
    property var screen: null
    property point at
    property var widget: null
    property bool open: false
    readonly property var about: widget ? Widgets.catalog.find(kind => kind.kind === widget.kind) : null
    property bool showing: false   // until it has faded
    property var turns: ({})   // by name: the widgets of the screen with it changed
    property var without: []   // and without it

    function ask(screen, at, widget) {
        if (Arrange.editing) return;
        const kind = widget ? Widgets.catalog.find(kind => kind.kind === widget.kind) : null, found = {};
        const list = Widgets.shown(screen), index = list.findIndex(other => Widgets.same(other, widget));
        if (widget && index < 0) return;
        for (const one of kind?.versions ?? []) {
            const next = Widgets.isLook(widget, one) ? null : Widgets.turned(list, index, one, screen);
            if (next) found[one.name] = next;
        }
        host.screen = screen;
        host.at = at;
        host.widget = widget;
        without = widget ? Widgets.loosen(list, index).filter((other, i) => i !== index) : [];
        turns = found;
        open = true;
        Menus.opened(host);
    }
    function close() { open = false; }
    function choose(command) {
        if (turns[command]) Widgets.put(screen.name, turns[command]);
        else if (command === "Remove") Widgets.put(screen.name, without);
        else if (command === "Change wallpaper") Wallpapers.toggle();
        else Arrange.ask(screen.name);
    }

    Connections { target: Menus; function onDesktop(screen, at, widget) { host.ask(screen, at, widget); } }
    Connections { target: Quickshell; function onScreensChanged() { if (host.open && !Quickshell.screens.includes(host.screen)) host.close(); } }   // unplugged
    IpcHandler {
        target: "desktop"
        function menu(screen: string, x: real, y: real): void {
            const on = Quickshell.screens.find(one => one.name === screen);
            if (on) host.ask(on, Qt.point(x, y), null);
        }
    }

    LazyLoader {
        active: host.open || host.showing
        PanelWindow {   // a press anywhere else only closes it
            id: panel
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "sula-catcher"
            mask: Region { item: host.open ? area : null }
            onBackingWindowVisibleChanged: if (backingWindowVisible) show()
            Connections { target: host; function onTurnsChanged() { if (panel.backingWindowVisible) panel.show(); } }
            Connections { target: host; function onOpenChanged() { if (!host.open) menu.open = false; } }
            function show() { menu.show(host.at.x, host.at.y); }

            ClickGuard {}
            MouseArea { id: area; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: host.close() }
            ContextMenu {
                id: menu
                area: panel.contentItem
                title: host.about?.name ?? "Desktop"
                symbol: host.about?.symbol ?? Icons.computer
                note: host.about?.versions.find(one => Widgets.isLook(host.widget, one))?.name ?? ""
                symbols: {
                    const all = {};
                    for (const one of host.about?.versions ?? []) all[one.name] = ({ small: Icons.plateSmall, wide: Icons.plateWide, large: Icons.plateLarge })[one.size];
                    return all;
                }
                commands: {
                    const edit = Menus.bars.some(bar => bar.screen?.name === host.screen?.name) ? ["Edit desktop"] : [];   // it is done from the bar
                    if (!host.widget) return [...edit, "Change wallpaper"];
                    const versions = Object.keys(host.turns);
                    return [...versions, ...(versions.length ? [""] : []), ...edit, "Remove"];
                }
                onChosen: command => host.choose(command)
                onThereChanged: if (there && commands.includes("Edit desktop")) Arrange.expect(host.screen.name); else Arrange.unexpect()
                Component.onDestruction: Arrange.unexpect()
                onOpenChanged: if (!open) host.close()
                onVisibleChanged: Qt.callLater(() => host.showing = menu?.visible ?? false)
            }
        }
    }
}
