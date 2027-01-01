pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// One menu open at a time, whatever the screen.
Singleton {
    property var bars: []     // their windows
    property var host: null   // the MenuHost last opened

    // The one made as the button went down, to be ready when it is let go
    property var coming: null
    function abandon() {   // let go somewhere else
        coming?.abandon();
        coming = null;
    }

    // The arrows are moving the selection in the menu that is open (MenuKeys): the pointer lights nothing until it moves
    property bool keyed: false

    // The line that was chosen and blinks before its menu closes: no other can be chosen meanwhile (MenuRow)
    property Item choosing: null

    // A shortcut asks for a menu by name; the bar of the focused screen opens it.
    signal asked(string name)

    // A widget asks the bar of its screen for the item with the same menu: the one that has it fills
    // in `ask` (MenuHost.offer). None, when it is not in the bar.
    signal sought(var ask)
    function seek(name, screen) {
        const ask = { name: name, screen: screen, host: null, item: null, content: null };
        sought(ask);
        return ask.host ? ask : null;
    }

    // A right click on the desktop, or on one of its widgets (else null). See DesktopMenu
    signal desktop(var screen, var at, var widget)
    signal desktopPressed(var screen, var at, var widget)   // it is only made
    // On the bar: on a module, or where there is none (""). The same menu
    signal bar(var screen, var at, string module)
    signal barPressed(var screen, var at, string module)
    property string barHeld: ""   // the screen whose bar has it open
    property string barModule: ""   // and the module it is of: lit meanwhile, as what holds the clicks takes the pointer from it

    // A right click outside a menu closes it and opens the one of what is there, as in macOS. In the same window
    // the click goes on by itself; one that a catcher took is told here. An icon of the dock, the bar or the desktop: not an app's window.
    signal overDock(var ask)
    signal overBar(var ask)
    signal overDesktop(var ask)
    function again(screen, at) {
        const ask = { screen: screen, at: at, taken: false };
        overDock(ask);
        if (!ask.taken) overBar(ask);
        if (!ask.taken) overDesktop(ask);
    }

    // A left click outside a menu only closes it, but one on a widget that opens a menu goes on to that one, as between the items of the bar.
    // It gives the MenuHost that took it, or null.
    signal overWidget(var ask)
    function swap(screen, at) {
        const ask = { screen: screen, at: at, host: null };
        overWidget(ask);
        return ask.host;
    }

    // Another workspace is on this screen: what was opened over the last one closes
    signal left(string screenName)
    Variants {
        model: Hyprland.monitors.values
        QtObject {
            required property var modelData
            readonly property string shown: modelData.activeWorkspace?.name ?? ""   // not the id: named ones may all share one
            property string before: ""
            onShownChanged: { if (before !== "" && shown !== "") Menus.left(modelData.name); if (shown !== "") before = shown; }
            Component.onCompleted: before = shown
        }
    }

    function opened(by) {
        if (host && host !== by) host.close();
        host = by;
    }
}
