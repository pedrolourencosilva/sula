import QtQuick
import qs.common.options

// Says when a window's glass can start to move. Its first frame must be on the screen and, with the
// liquid glass, the pictures of what is behind on the GPU: coming during the move, they took two to
// four frames from it (measured).
Item {
    id: start
    required property MenuGlass plate
    property bool ready: false
    property bool held: false              // made before it is asked for: it waits, with nothing running
    property bool shown: false
    // The opacity of what the window holds before it fades in: too faint to see, but Qt draws it. At 0 it
    // drew the texts for the first time half way through the move, which stopped for 20 to 35 ms.
    readonly property real unseen: 0.0015
    property int frames: 1                 // drawn after the pictures came, for them to go up; each is 8 ms of waiting
    function reset() { ready = false; shown = false; }   // its window is hidden, and may come back
    readonly property real longest: 0.15   // seconds: a picture that is late or never comes does not hold the menu

    Connections {
        target: start.Window.window
        enabled: !start.shown
        function onFrameSwapped() {
            start.shown = true;
            if (!Options.liquid) start.ready = true;
        }
    }
    FrameAnimation {
        property int quiet: 0
        running: start.shown && !start.ready && !start.held
        onRunningChanged: if (running) quiet = 0
        onTriggered: {
            if (start.plate.settled) quiet++;
            if (quiet >= start.frames || elapsedTime > start.longest) start.ready = true;
        }
    }
}
