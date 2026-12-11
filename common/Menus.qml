pragma Singleton
import Quickshell

// One menu open at a time, whatever the screen.
Singleton {
    property var bars: []     // their windows
    property var host: null   // the MenuHost last opened

    function opened(by) {
        if (host && host !== by) host.close();
        host = by;
    }
}
