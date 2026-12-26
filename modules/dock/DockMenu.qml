import QtQuick
import qs.common
import qs.modules.menus
import qs.common.state
import "../../common/state/search.js" as Find

// The right click menu of an app in the dock: its windows, when there are several, and what can be done with it.
ContextMenu {
    id: menu
    required property var dock
    property string key: ""
    property var listed: []   // the windows it offers
    area: dock.contentItem
    origin: dock.origin
    side: dock.side   // out of the dock
    centred: true   // on the icon
    title: Dock.name(key)
    appIcon: Dock.icon(key)
    function offer(app, along) {
        key = app;
        const own = Dock.commands(app), many = Dock.windows(app).length;
        // Its windows first, the last used on top, when there is more than one: as many as the screen has room for, up to 10.
        // The launcher has them all
        const room = Math.floor((dock.screen.height - dock.reach - 2 * pad) / Theme.menuRowHeight) - own.length - 2;
        listed = many > 1 ? Launch.windowsOf(app).slice(0, Math.max(2, Math.min(10, room))) : [];
        const names = {}, places = {}, icons = {};
        listed.forEach((window, i) => {
            names["window:" + i] = Find.shortTitle(window.title, title) || title;
            places["window:" + i] = Launch.placeOf(window);
            icons["window:" + i] = Icons.plateWide;
        });
        labels = names;
        notes = places;
        symbols = icons;
        strong = "window:" + listed.findIndex(window => window.activated);
        commands = listed.length > 0 ? [...Object.keys(names), "", ...own] : own;
        note = many === 0 ? "" : many === 1 ? "1 window" : many + " windows";
        const at = dock.box(along, dock.reach + 8, 0, 0);
        show(at.x, at.y);
    }
    onChosen: command => {
        if (!command.startsWith("window:")) { Dock.run(key, command); return; }
        const window = listed[Number(command.slice(7))];
        if (Dock.windows(key).includes(window)) Dock.go(window);   // not one closed meanwhile
    }
}
