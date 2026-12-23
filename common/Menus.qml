pragma Singleton
import Quickshell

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

    function opened(by) {
        if (host && host !== by) host.close();
        host = by;
    }
}
