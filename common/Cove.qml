pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire

// One listener for the shell, regardless of the number of bars. PipeWire opens
// a stream only for the length of a cue. scripts/cove and sddm/Refusal.qml share this gain.
Singleton {
    id: cove
    readonly property bool allowed: Quickshell.env("KYMA_SOUNDS") !== "0"   // in this session
    readonly property bool enabled: allowed && Options.sounds
    readonly property string streamName: "kyma-cove"

    property real lastPlayed: 0
    function play(cue, volume = 0.6) {
        if (!enabled || !Pipewire.defaultAudioSink) return;
        // After a silence the output may be asleep; the script checks, and wakes it before the cue.
        const now = Date.now(), rested = now - lastPlayed > 4500;
        lastPlayed = now;
        if (rested) { Quickshell.execDetached([Quickshell.shellDir + "/scripts/cove", cue, String(volume)]); return; }
        Quickshell.execDetached(["pw-play", "--media-role", "Notification",
            "--properties", "{ node.name = " + streamName + " }",
            "--latency", "10ms", "--volume", String(volume),
            Quickshell.shellDir + "/sounds/cove/" + cue + ".wav"]);
    }

    function toggle(on) { play(on ? "switch-on" : "switch-off"); }

    // Reuse the short volume cue for a single action. Only continuous controls
    // need the repeat limiter below.
    function tap() { play("volume"); }
    function switcherStep() { play("key-1", 0.3); }

    // Writing in a field: softer than a tap, never the same cue twice in a row, and lower when
    // deleting. A held key is thinned out; what is left over is dropped, not played late.
    property int lastKey: 0
    property real lastTyped: 0
    function typed(deleted) {
        const now = Date.now();
        if (now - lastTyped < 60) return;
        lastTyped = now;
        lastKey = (lastKey + 1 + Math.floor(Math.random() * 2)) % 3;
        play(deleted ? "key-delete" : "key-" + (lastKey + 1));
    }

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

    // One udev event per physical device, not one per interface on a hub.
    Process {
        running: cove.enabled
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=usb/usb_device"]
        stdout: SplitParser {
            onRead: line => {
                const event = line.match(/^UDEV\s*\[[^\]]+\]\s+(add|remove)\s/);
                if (event) cove.device(event[1] === "add");
            }
        }
    }

    // Collapse bursts from hubs and several devices going away together.
    function device(added) {
        if (startup.running || devices.running) return;
        play(added ? "connect" : "disconnect");
        devices.start();
    }
    Timer { id: devices; interval: 450 }

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!battery?.ready && battery.isPresent
    readonly property bool unplugged: UPower.onBattery
    readonly property int charge: Math.ceil((battery?.percentage ?? 0) * 100)
    property var lastUnplugged: null
    property bool warned: false
    onHasBatteryChanged: powerChange.restart()
    onUnpluggedChanged: powerChange.restart()
    onChargeChanged: powerChange.restart()
    Timer {
        id: powerChange
        interval: 350
        onTriggered: if (!startup.running) cove.updatePower()
    }
    function updatePower() {
        if (!enabled || !hasBattery) { lastUnplugged = null; warned = false; return; }
        const changed = lastUnplugged !== null && lastUnplugged !== unplugged;
        lastUnplugged = unplugged;
        if (!unplugged || charge > 6) warned = false;
        if (unplugged && charge <= 5 && !warned) {
            warned = true;
            play("critical");
        } else if (changed) device(!unplugged);
    }

    // Ignore initial discovery and transient profile changes during pairing.
    readonly property var connected: enabled ? Bluetooth.devices.values
        .filter(d => d.connected && !d.pairing)
        .map(d => d.dbusPath).sort() : []
    property var known: []
    onConnectedChanged: settle.restart()
    Component.onCompleted: startup.start()
    Timer {
        id: startup
        interval: 1500
        onTriggered: {
            cove.known = cove.connected;
            cove.updatePower();
        }
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: {
            if (startup.running) return;
            const added = cove.connected.some(path => !cove.known.includes(path));
            const removed = cove.known.some(path => !cove.connected.includes(path));
            cove.known = cove.connected;
            if (added || removed) cove.device(added);
        }
    }
}
