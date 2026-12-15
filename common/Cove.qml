pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

// One listener for the shell, regardless of the number of bars. PipeWire opens
// a stream only for the length of a cue, at the gain used in the sound lab.
Singleton {
    id: cove
    readonly property bool enabled: Quickshell.env("KYMA_SOUNDS") !== "0"
    readonly property string streamName: "kyma-cove"

    function play(cue) {
        if (!enabled || !Pipewire.defaultAudioSink) return;
        Quickshell.execDetached(["pw-play", "--media-role", "Notification",
            "--properties", "{ node.name = " + streamName + " }",
            "--latency", "10ms", "--volume", "0.45",
            Quickshell.shellDir + "/sounds/cove/" + cue + ".wav"]);
    }

    function toggle(on) { play(on ? "switch-on" : "switch-off"); }

    // Reuse the short volume cue for a single action. Only continuous controls
    // need the repeat limiter below.
    function tap() { play("volume"); }

    // Coalesce dragging and key repeat, including the last change in a burst.
    function level() {
        if (!enabled) return;
        if (spacing.running) { spacing.pending = true; return; }
        tap();
        spacing.start();
    }
    Timer {
        id: spacing
        property bool pending: false
        interval: 115
        onTriggered: {
            if (!pending) return;
            pending = false;
            cove.level();
        }
    }

    // Ignore initial discovery and transient profile changes during pairing.
    readonly property var connected: enabled ? Bluetooth.devices.values
        .filter(d => d.paired && d.connected && d.icon.startsWith("audio"))
        .map(d => d.dbusPath).sort() : []
    property var known: []
    onConnectedChanged: settle.restart()
    Component.onCompleted: startup.start()
    Timer {
        id: startup
        interval: 1500
        onTriggered: cove.known = cove.connected
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: {
            if (startup.running) return;
            const added = cove.connected.some(path => !cove.known.includes(path));
            const removed = cove.known.some(path => !cove.connected.includes(path));
            cove.known = cove.connected;
            if (added || removed) cove.play(added ? "connect" : "disconnect");
        }
    }
}
