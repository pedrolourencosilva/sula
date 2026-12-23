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

    // A shortcut asks for a menu by name; the bar of the focused screen opens it.
    signal asked(string name)

    // A right click on the desktop, or on one of its widgets (else null). See DesktopMenu
    signal desktop(var screen, var at, var widget)
    signal desktopPressed(var screen, var at, var widget)   // it is only made

    // Another workspace is on this screen: what was opened over the last one closes (Pedro, 2026-12-23)
    signal left(string screenName)
    Variants {
        model: Hyprland.monitors.values
        QtObject {
            required property var modelData
            readonly property int shown: modelData.activeWorkspace?.id ?? 0
            property int before: 0
            onShownChanged: { if (before !== 0 && shown !== 0) Menus.left(modelData.name); if (shown !== 0) before = shown; }
            Component.onCompleted: before = shown
        }
    }

    function opened(by) {
        if (host && host !== by) host.close();
        host = by;
    }
}
