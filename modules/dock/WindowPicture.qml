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
    readonly property bool taking: source !== null && !done
    // Its shape as captured: what Hyprland lists for a window on another workspace can be old
    property size full: Qt.size(Math.max(1, size.width), Math.max(1, size.height))

    property bool done: false
    property bool wanted: false
    property var source: null
    property int tries: 0
    readonly property bool came: capture.item?.hasContent ?? false
    Timer {   // a capture that fails says nothing: asked for again, a few times
        interval: 150
        running: shot.on && shot.taking && !shot.came
        onTriggered: { shot.source = null; if (++shot.tries < 4) shot.wanted = false; }
    }
    Timer {
        interval: shot.settle
        running: shot.on && Captures.calm && shot.needed && !shot.wanted
        onTriggered: {
            shot.wanted = true;
            // Hyprland gives a crowded window a negative size, and a capture of it, or of one that is gone, ends the shell
            if (shot.size.width < 1 || shot.size.height < 1) return;
            shot.source = Hyprland.toplevels.values.find(w => w.address === shot.address)?.wayland ?? null;
        }
    }
    Item {
        id: whole
        visible: false   // the capture, only until `small` is drawn
        width: Math.max(1, shot.size.width)
        height: Math.max(1, shot.size.height)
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
        // The first to end after the picture came may be of a frame begun before it, and blank: the second has it for sure
        property int drawn: 0
        onScheduledUpdateCompleted: {
            if (shot.done || !shot.came || ++drawn < 2) return;
            shot.done = true;
            opacity = 1;
        }
    }
    // A rounded box round it is drawn again only when something in it changes: a touch of opacity asks for it, until the picture is drawn
    FrameAnimation { running: shot.taking && shot.came; onTriggered: { small.scheduleUpdate(); small.opacity = small.opacity === 1 ? 0.99 : 1; } }
}
