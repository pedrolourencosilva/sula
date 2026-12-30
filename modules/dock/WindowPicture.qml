import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common.state

// A still picture of a window, taken once, when it is `needed`. The capture is as large as the window, so it is kept only until it is
// drawn at half the size. While `taking` it has to be drawn, even if it can hardly be seen: what is not drawn takes no picture.
Item {
    id: shot
    required property string address   // as Hyprland tells it, without the 0x
    required property size size        // of the window there, now
    property bool on: true             // captures may be asked for
    property bool needed: true
    property int settle: 1             // needed for this long before it is asked for, in ms
    readonly property bool taken: done
    readonly property bool taking: source !== null && !kept
    readonly property bool asking: source !== null && !done   // Hyprland may still be at it
    // Its shape as captured: what Hyprland lists for a window on another workspace can be old
    property size full: Qt.size(Math.max(1, size.width), Math.max(1, size.height))

    property bool done: false     // there to be seen
    property bool kept: false     // for good: the capture may go
    property bool wanted: false
    property size held: Qt.size(1, 1)   // its size as it is asked for: one that changes on the way leaves the picture blank
    property var source: null
    property int tries: 0
    readonly property bool came: capture.item?.hasContent ?? false
    // A copy is made only when the window is drawn again. One still asked for when the capture goes would be made without it, and blank the
    // picture: so some frames are drawn after the last is asked for, and only then may the capture go
    Timer { interval: 250; running: small.rested; onTriggered: shot.kept = true }
    Timer {   // a capture that fails says nothing: asked for again, a few times
        interval: 150
        running: shot.on && shot.asking && !shot.came
        onTriggered: { shot.source = null; if (++shot.tries < 4) shot.wanted = false; }
    }
    Timer {   // Hyprland gives a crowded window a negative size, and a capture of it, or of one that is gone, ends the shell
        interval: shot.settle
        running: shot.on && Captures.calm && shot.needed && !shot.wanted && shot.size.width >= 1 && shot.size.height >= 1
        onTriggered: {
            shot.wanted = true;
            shot.held = shot.size;
            shot.source = Hyprland.toplevels.values.find(w => w.address === shot.address)?.wayland ?? null;
        }
    }
    Item {
        id: whole
        visible: false   // the capture, only until `small` is drawn
        width: shot.held.width
        height: shot.held.height
        Loader {
            id: capture
            anchors.fill: parent
            active: shot.taking
            sourceComponent: ScreencopyView {
                captureSource: shot.source
                live: false
                onHasContentChanged: if (hasContent) {
                    if (sourceSize.width > 0) shot.full = Qt.size(sourceSize.width / Screen.devicePixelRatio, sourceSize.height / Screen.devicePixelRatio);
                }
            }
        }
    }
    ShaderEffectSource {
        id: small
        anchors.fill: parent
        sourceItem: whole
        live: false
        smooth: true
        mipmap: true
        // Never changed once made, even if the capture has another size (a window on a screen of another scale): it came out blank
        textureSize: Qt.size(Math.ceil(whole.width * Screen.devicePixelRatio / 2), Math.ceil(whole.height * Screen.devicePixelRatio / 2))
        // The first to end after the picture came may be of a frame begun before it, and blank, and now and then the second too: that one is
        // shown, and some more follow
        property int drawn: 0
        readonly property bool still: drawn >= 10
        property int rest: 0   // frames drawn since
        readonly property bool rested: rest >= 4
        onScheduledUpdateCompleted: {
            if (still || !shot.came || ++drawn < 2) return;
            shot.done = true;
        }
    }
    // A rounded box round it is drawn again only when something in it changes: a touch of opacity asks for it, until the picture is drawn
    FrameAnimation {
        running: shot.taking && shot.came && !small.rested
        onTriggered: {
            if (small.still) small.rest++;
            else small.scheduleUpdate();
            small.opacity = small.rested || small.opacity < 1 ? 1 : 0.99;
        }
    }
}
