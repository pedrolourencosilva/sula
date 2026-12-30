import QtQuick
import qs.common.options

// The line chosen in a menu goes off and on again, and then it is done, as in macOS. Not in what stays open.
Timer {
    id: blink
    property bool on: false      // from the click until the menu has gone: the line stays lit then
    property bool dark: false
    signal done()
    function begin() {
        on = true;
        if (Accessibility.reduceMotion) { done(); return; }
        dark = true;
        restart();
    }
    function cancel() { stop(); dark = false; on = false; }
    function lights(pointed) { return on ? !dark : pointed; }
    interval: dark ? Theme.blinkOff : Theme.blinkOn
    onTriggered: { if (dark) { dark = false; restart(); } else done(); }
}
