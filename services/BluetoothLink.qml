pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.common
import qs.common.state

// Connects and pairs Bluetooth devices, one at a time, and looks for new ones.
// Here and not in the menu, so that closing it does not leave a pairing halfway.
// What needs a code comes from the pairing agent (native/sula-bluetooth.c), a process of its own that
// opens a connection for each question; `phase` is where that question is.
Singleton {
    id: link

    property bool wanted: false   // the list of devices is showing
    property var device: null     // the one being connected or paired
    property var failed: null     // the last one that could not be
    property string problem: ""   // and why, in a word or two

    // --- on and off ---

    // The radio takes a second or two, and until then BlueZ refuses another change ("Busy"). Written to Quickshell's `enabled`,
    // the second of two quick clicks was lost, and the switch went back by itself. Here the last one asked for is kept, and
    // sent again until it is taken.
    readonly property bool powered: goal ?? Bluetooth.defaultAdapter?.enabled ?? false
    property var goal: null       // what was asked for, until the radio is there
    function power(on) {
        if (!Bluetooth.defaultAdapter) return;
        goal = on;
        switching.tries = 0;
        lag.stop();
        if (!switching.running) switching.send();
    }
    function arrived() {
        if (goal !== null && !switching.running && switching.sent === goal && Bluetooth.defaultAdapter?.enabled === goal) goal = null;
    }
    Process {
        id: switching
        property bool sent: false
        property int tries: 0
        function send() {
            const adapter = Bluetooth.defaultAdapter;
            if (link.goal === null) return;
            if (!adapter) { link.goal = null; return; }
            sent = link.goal;
            command = ["busctl", "--system", "--timeout=10", "set-property", "org.bluez", "/org/bluez/" + adapter.adapterId,
                "org.bluez.Adapter1", "Powered", "b", String(sent)];
            running = true;
        }
        onExited: code => {
            if (code !== 0 && ++tries > 12) { link.goal = null; return; }   // blocked, or broken: the switch says how it is
            if (code !== 0) again.restart();
            else if (sent !== link.goal) send();
            else { lag.restart(); link.arrived(); }
        }
    }
    Timer { id: again; interval: 250; onTriggered: if (!switching.running) switching.send() }
    Timer { id: lag; interval: 2000; onTriggered: link.goal = null }   // taken, but the news of it never came
    Connections {
        target: Bluetooth.defaultAdapter
        function onEnabledChanged() { link.arrived(); link.scan(); link.expose(); }   // the list may have been opened before it was on
    }

    // --- the question of the agent ---

    // "" none, "ask" waits for an answer here, "wait" for the other side, then "accepted" or "refused" for a moment
    property string phase: ""
    readonly property bool asking: phase !== ""
    // What was asked, kept after it ends, while it goes away.
    property string kind: ""      // confirm, authorize, pin, passkey or show
    property string path: ""      // of the device
    property string code: ""
    property int entered: -1      // keys typed of a code shown; -1: this keyboard does not tell
    readonly property var asker: Bluetooth.devices.values.find(d => d.dbusPath === path) ?? null
    property bool incoming: false // the other side started it
    property bool shown: false    // the Bluetooth menu is open and shows it
    // It needs a menu of its own, which the bar of the focused screen brings (Bar). One already open stays: this waits.
    readonly property bool due: phase === "ask" && !shown && !(Menus.host?.open ?? false)
    property var line: null       // the conversation
    property double since: 0
    signal refused()

    function iconOf(device) {
        const type = device?.icon ?? "";
        return /^audio-head/.test(type) ? Icons.headphones
            : /^audio/.test(type) ? Icons.speaker
            : /^input-(mouse|tablet)/.test(type) ? Icons.mouse
            : /^input-keyboard/.test(type) ? Icons.keyboard
            : /^input-gaming/.test(type) ? Icons.gamepad
            : /^phone/.test(type) ? Icons.phone
            : /^computer/.test(type) ? Icons.computer
            : Icons.bluetooth;
    }

    // The agent runs: without it, only what needs no code can pair. Looked at when the list opens.
    property bool ready: false
    Process {
        id: look
        command: ["sh", "-c", 'pgrep -u "$(id -u)" -x sula-bluetooth >/dev/null']
        onExited: code => link.ready = code === 0
    }

    SocketServer {
        active: true
        path: Quickshell.env("SULA_BLUETOOTH_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/sula-bluetooth.sock"
        handler: Socket {
            id: conversation
            parser: SplitParser { onRead: text => link.hear(conversation, text) }
            onConnectedChanged: if (!connected && link.line === conversation) link.ended()
        }
    }

    function hear(from, text) {
        const words = text.split(" ");
        if (line === from) { entered = Number(words[3] ?? -1); return; }   // one more key
        if (asking && phase !== "accepted" && phase !== "refused") { from.connected = false; return; }
        rest.stop();
        line = from;
        kind = words[0];
        path = words[1] ?? "";
        code = words[2] ?? "";
        entered = Number(words[3] ?? -1);
        incoming = !pairing.running || device?.dbusPath !== path;
        since = Date.now();
        phase = "ask";
    }
    function say(text) {
        if (phase !== "ask" || !line) return;
        const to = line;
        line = null;
        to.write(text + "\n");
        to.flush();
        phase = "wait";
        if (incoming) { if (asker?.paired) settle(true, ""); else patience.restart(); }
    }
    function accept() { say("yes"); }
    function answer(text) { say("text " + text); }
    // Given up here: no shake, it goes back at once.
    function cancel() {
        if (phase !== "ask" && phase !== "wait") return;
        const to = line;
        line = null;
        if (to) to.connected = false;   // the agent takes it as a no
        if (path !== "") Quickshell.execDetached(["busctl", "--system", "call", "org.bluez", path, "org.bluez.Device1", "CancelPairing"]);
        patience.stop();
        phase = "";
        if (pairing.running) { pairing.given = true; pairing.running = false; }
    }
    // The agent hung up without an answer from here: the other side gave up, or too long passed.
    function ended() {
        line = null;
        if (phase !== "ask") return;
        if (kind === "show" && (asker?.paired ?? false)) settle(true, "");
        else if (incoming) settle(false, Date.now() - since > 55000 ? "No response" : "Pairing refused");
        else phase = "wait";   // the call to Pair says why
    }
    function settle(worked, why) {
        patience.stop();
        const to = line;
        line = null;
        if (to) to.connected = false;
        if (worked && incoming && asker) asker.trusted = true;   // so that it can connect by itself from now on
        if (!worked && incoming) { failed = asker; problem = why; }
        if (!asking) return;
        Cove.play(worked ? "accepted" : "refused");
        phase = worked ? "accepted" : "refused";
        if (!worked) refused();
        rest.restart();
    }
    Timer { id: rest; interval: Theme.authHold; onTriggered: link.phase = "" }
    Timer { id: patience; interval: 40000; onTriggered: link.settle(false, "No response") }   // said yes, and nothing more came
    Connections {   // the other side started it, so nothing here waits for an answer from BlueZ
        target: link.incoming && (link.phase === "wait" || link.phase === "ask" && link.kind === "show") ? link.asker : null
        function onPairedChanged() { if (link.asker?.paired) link.settle(true, ""); }
        function onConnectedChanged() { if (!link.asker?.connected && !link.asker?.paired) link.settle(false, "Pairing refused"); }
    }

    // --- searching ---

    // Searching gets in the way of connecting, so it waits.
    readonly property bool scanning: wanted && device === null && !asking
    property bool started: false  // the search going on is ours: other programs search too

    function open(target) {
        if (pairing.running || joining.running || phase === "ask" || phase === "wait") return;
        failed = null;
        device = target;
        if (target.paired) target.connect();
        else pairing.running = true;
    }
    function finish(worked, why = "Could not connect") {
        if (!worked) { failed = device; problem = why; }
        device = null;
    }

    // Asking again too soon is ignored, so this also runs when the search starts or stops.
    function scan() {
        const adapter = Bluetooth.defaultAdapter;
        if (!adapter?.enabled) { started = false; return; }
        if (scanning && !adapter.discovering) { adapter.discovering = true; started = true; }
        else if (!scanning && started && adapter.discovering) { adapter.discovering = false; started = false; }
    }
    onScanningChanged: scan()
    onWantedChanged: {
        if (wanted) look.running = true;
        else failed = null;
        // A device that went away in the middle never says that it failed.
        if (wanted && !pairing.running && !joining.running && device?.state !== BluetoothDeviceState.Connecting) device = null;
        expose();
    }
    onReadyChanged: expose()
    Connections {
        target: Bluetooth.defaultAdapter
        function onDiscoveringChanged() { link.scan(); }
    }

    // New devices find this computer only while the list shows, and if it can answer
    // them. BlueZ ends it by itself after three minutes, whatever happens to sula.
    property bool exposed: false   // by us: other programs do it too
    function expose() {
        const adapter = Bluetooth.defaultAdapter;
        if (!adapter?.enabled) { exposed = false; return; }
        if (wanted && ready && !adapter.discoverable) { adapter.discoverable = true; exposed = true; }
        else if (!wanted && exposed) { adapter.discoverable = false; exposed = false; }
    }

    // --- pairing and connecting ---

    // Not Quickshell's pair(): it does not say why it failed. Killed, BlueZ gives the pairing up.
    Process {
        id: pairing
        property bool given: false   // up, from here
        command: ["busctl", "--system", "--timeout=120", "call", "org.bluez",
            link.device?.dbusPath ?? "", "org.bluez.Device1", "Pair"]
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            const gone = given, coded = link.asking && !link.incoming;
            given = false;
            if (gone) { link.device = null; return; }
            if (code === 0) {
                if (coded) link.settle(true, "");
                if (link.device) link.device.trusted = true;   // so that it can connect by itself from now on
                joining.running = true;
                return;
            }
            const why = /time(d )?out/i.test(complaint.text) ? "No response" : coded ? "Pairing refused" : "Could not pair";
            link.finish(false, why);
            if (coded) link.settle(false, why);
        }
    }
    Connections {
        target: link.device
        function onStateChanged() {
            if (pairing.running || joining.running || !link.device.paired) return;
            if (link.device.state === BluetoothDeviceState.Connected) link.finish(true);
            else if (link.device.state === BluetoothDeviceState.Disconnected) link.finish(false);
        }
    }
    // Pairing already counts as connected, and Quickshell refuses to connect twice, but
    // sound and the like still need it.
    Process {
        id: joining
        command: ["busctl", "--system", "--timeout=40", "call", "org.bluez",
            link.device?.dbusPath ?? "", "org.bluez.Device1", "Connect"]
        onExited: code => link.finish(code === 0)
    }
}
