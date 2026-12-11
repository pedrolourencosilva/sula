pragma Singleton
import Quickshell

// One menu open at a time, whatever the screen.
Singleton {
    property var bars: []     // their windows
    property var host: null   // the MenuHost last opened

    // A shortcut asks for a menu by name; the bar of the focused screen opens it.
    signal asked(string name)

    function opened(by) {
        if (host && host !== by) host.close();
        host = by;
    }
}
