import QtQuick

// Runs something once what was just made is on the screen: the first frame of new content is slow, and a spring that starts
// before it jumps over that time. What is waited for must be drawn (clipped or faint, not invisible).
Item {
    id: after
    property var job: null
    property int swaps: 0
    function then(what) {
        job = what;
        swaps = 2;   // the first may be of a frame already on its way
        Window.window.update();
    }
    Connections {
        target: after.Window.window
        enabled: after.swaps > 0
        function onFrameSwapped() {
            if (--after.swaps > 0) { after.Window.window.update(); return; }
            const what = after.job;
            after.job = null;
            what?.();
        }
    }
}
