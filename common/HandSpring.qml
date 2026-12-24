import QtQuick

// The spring of something carried by the pointer: let go, it leaves with the speed of the hand.
Spring {
    property real spot: 0      // where the hand was, and its speed there
    property real pace: 0
    property double when: 0
    readonly property int memory: 80     // ms: held still for longer, it has no speed
    readonly property real most: 2000    // px/s: past it, it would fly by its place

    function follow(at) {
        const now = Date.now(), seconds = (now - when) / 1000;
        if (seconds <= 0) return;   // counted with the next one
        pace = 1000 * seconds > memory ? 0 : 0.4 * pace + 0.6 * (at - spot) / seconds;
        spot = at;
        when = now;
    }
    function speed() { return Date.now() - when > memory ? 0 : Math.max(-most, Math.min(most, pace)); }
    function carry() { follow(target); snap(); }   // in `onTargetChanged`, while it is held
    function letGo() { velocity = speed(); start(); }
}
