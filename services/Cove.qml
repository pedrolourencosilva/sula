pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import qs.common.options

// One listener for the shell, regardless of the number of bars.
Singleton {
    id: cove
    readonly property bool allowed: Quickshell.env("SULA_SOUNDS") !== "0"   // in this session
    readonly property bool interfaceSounds: Options.sounds
    readonly property bool notificationSounds: Options.notificationSounds
    readonly property real volume: Options.soundVolume
    readonly property bool enabled: allowed && interfaceSounds
    readonly property bool notificationEnabled: allowed && notificationSounds
    readonly property bool interfaceAudible: enabled && volume > 0
    readonly property string streamName: "sula-cove"
    readonly property var output: Pipewire.defaultAudioSink
    readonly property string readyOutput: {
        const name = output?.name ?? "";
        if (!Options.ready || !(enabled || notificationEnabled) || volume <= 0 || output?.audio?.muted) return "";
        const slowResume = output?.properties?.["node.slow-resume"];
        return /hdmi/i.test(name) || slowResume === "true" || slowResume === "1" ? name : "";
    }

    PwObjectTracker { objects: cove.output && (cove.enabled || cove.notificationEnabled) ? [cove.output] : [] }

    // Keep only the selected slow output ready. This stream belongs to the shell
    // and ends when the output changes, is muted or both categories are disabled.
    Process { id: keepReady }
    onReadyOutputChanged: Qt.callLater(updateReadyOutput)
    function updateReadyOutput() {
        if (readyOutput === "") keepReady.running = false;
        else keepReady.exec([Quickshell.shellDir + "/scripts/cove", "--keep-ready", readyOutput]);
    }

    function setInterfaceSounds(on) { return Options.set("interfaceSounds", on); }
    function setNotificationSounds(on) { return Options.set("notificationSounds", on); }
    function setVolume(value) { return Options.set("soundVolume", value); }

    property real lastPlayed: 0
    onOutputChanged: lastPlayed = 0
    function play(cue, cueVolume = 0.6) {
        const enabledForCue = cue === "notification" ? notificationEnabled : enabled;
        const gain = cueVolume * volume;
        if (!enabledForCue || !Options.ready || !output || !(gain > 0)) return;
        // After a silence the output may be asleep; the script checks, and wakes it before the cue.
        const now = Date.now(), rested = now - lastPlayed > 4500;
        lastPlayed = now;
        if (rested) {
            Quickshell.execDetached([Quickshell.shellDir + "/scripts/cove", cue, String(gain), "--resolved"]);
            return;
        }
        Quickshell.execDetached(["pw-play", "--media-role", "Notification",
            "--properties", "{ node.name = " + streamName + " }",
            "--latency", "10ms", "--volume", String(gain),
            Quickshell.shellDir + "/assets/sounds/cove/" + cue + ".wav"]);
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
        if (!interfaceAudible) return;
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

    // Read the upstream port, which is still present when its device is removed.
    // An external hub can itself have hardwired devices, so check the whole route.
    FileView { id: usbPort; blockAllReads: true; printErrors: false }
    function internalUsbDevice(path) {
        const topology = path.match(/^(\/devices\/\S*\/usb(\d+))((?:\/\d+-\d+(?:\.\d+)*)*)$/);
        if (!topology) return false;
        if (!topology[3]) return true; // A USB root hub represents the controller itself.

        let parentPath = "/sys" + topology[1];
        let hub = "usb" + topology[2];
        let hubInterface = topology[2] + "-0:1.0";
        for (const child of topology[3].slice(1).split("/")) {
            const port = child.match(/[-.](\d+)$/)[1];
            usbPort.path = parentPath + "/" + hubInterface + "/" + hub + "-port" + port + "/connect_type";
            if (usbPort.text().trim() !== "hardwired") return false;
            parentPath += "/" + child;
            hub = child;
            hubInterface = child + ":1.0";
        }
        return true;
    }

    // One udev event per physical device, not one per interface on a hub.
    Process {
        running: cove.interfaceAudible
        command: ["sh", "-c", "w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "   // ends with a killed shell
            + "exec $w stdbuf -oL udevadm monitor --udev --subsystem-match=usb/usb_device"]
        stdout: SplitParser {
            onRead: line => {
                const event = line.match(/^UDEV\s*\[[^\]]+\]\s+(add|remove)\s+(\/devices\/\S+)\s+\(usb\)\s*$/);
                if (event && !cove.internalUsbDevice(event[2])) cove.device(event[1] === "add");
            }
        }
    }

    // Collapse bursts from hubs and several devices going away together.
    function device(added) {
        if (!interfaceAudible || startup.running || devices.running) return;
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
    onHasBatteryChanged: if (interfaceAudible) powerChange.restart()
    onUnpluggedChanged: if (interfaceAudible) powerChange.restart()
    onChargeChanged: if (interfaceAudible) powerChange.restart()
    Timer {
        id: powerChange
        interval: 350
        onTriggered: if (!startup.running) cove.updatePower()
    }
    function updatePower() {
        if (!interfaceAudible || !hasBattery) { lastUnplugged = null; warned = false; return; }
        const changed = lastUnplugged !== null && lastUnplugged !== unplugged;
        lastUnplugged = unplugged;
        if (!unplugged || charge > 6) warned = false;
        if (unplugged && charge <= 5 && !warned) {
            warned = true;
            play("critical");
        } else if (changed) device(!unplugged);
    }

    // Ignore initial discovery and transient profile changes during pairing.
    readonly property var connected: interfaceAudible ? Bluetooth.devices.values
        .filter(d => d.connected && !d.pairing)
        .map(d => d.dbusPath).sort() : []
    property var known: []
    onInterfaceAudibleChanged: {
        spacing.stop();
        spacing.pending = false;
        lastUnplugged = null;
        if (interfaceAudible) startup.restart();
        else {
            startup.stop();
            settle.stop();
            devices.stop();
            powerChange.stop();
        }
    }
    onConnectedChanged: if (interfaceAudible) settle.restart()
    Component.onCompleted: if (interfaceAudible) startup.start()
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
