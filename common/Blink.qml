import QtQuick
import qs.common.options

// The line chosen in a menu goes off and on again, and then it is done, as in macOS. Not in what stays open.
Timer {
    id: blink
    property int step: 0         // 0 at rest, 1 off, 2 on again, 3 done: it stays lit while the menu goes, and then rests
    readonly property bool on: step > 0
    readonly property bool busy: step === 1 || step === 2
    signal done()
    function begin() {
        step = Accessibility.reduceMotion ? 3 : 1;
        restart();
        if (step === 3) done();
    }
    function cancel() { stop(); step = 0; }
    function lights(pointed) { return on ? step !== 1 : pointed; }
    interval: step === 1 ? Theme.blinkOff : step === 2 ? Theme.blinkOn : 400
    onTriggered: {
        if (step === 3) { step = 0; return; }
        step++;
        restart();
        if (step === 3) done();
    }
}
