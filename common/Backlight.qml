import QtQuick
import Quickshell

// Compatibility adapter for the bar's slider and level indicator.
Scope {
    readonly property real max: DisplayBrightness.maximum
    readonly property real value: held && dragLevel >= 0 ? dragLevel : DisplayBrightness.level
    property bool held: false
    property real dragLevel: -1

    onHeldChanged: if (!held) dragLevel = -1

    function set(to): void {
        if (DisplayBrightness.request(to) && held)
            dragLevel = Math.min(1, Math.max(0.01, to));
    }
}
