pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Where sound comes out and goes in, and which one is in use.
Scope {
    id: root

    readonly property bool ready: Pipewire.ready
    // Whether PipeWire handles the sound here: not with PulseAudio, nor with no sound card (auto_null stands in for one).
    // By the devices and not the default one, which may be missing for an instant as it changes.
    readonly property bool present: Pipewire.nodes.values.some(node => node.name !== "auto_null"
        && (node.type === PwNodeType.AudioSink || node.type === PwNodeType.AudioSource))
    readonly property var outputs: state.sinks.map(node => state.device(node, true))
        .filter(device => device.available || device.id === currentOutput?.id)
    readonly property var inputs: state.sources.map(node => state.device(node, false))
        .filter(device => device.available || device.id === currentInput?.id)
    readonly property var currentOutput: state.current(Pipewire.defaultAudioSink, state.sinks, true)
    readonly property var currentInput: state.current(Pipewire.defaultAudioSource, state.sources, false)
    readonly property string portsError: state.error || (state.eventsFailed ? "events" : "")

    // Hold while a consumer needs live port names and availability.
    function acquire() {
        if (++state.users === 1) {
            state.eventsFailed = false;
            events.running = true;
            refresh();
        }
        let held = true;
        return function() {
            if (!held) return;
            held = false;
            if (--state.users !== 0) return;
            ++state.session;
            events.running = false;
            refreshDelay.stop();
            state.pending = false;
            state.ports = [];
            state.error = "";
            state.eventsFailed = false;
        };
    }

    function refresh(): void {
        if (state.users === 0) return;
        if (state.eventsFailed) {
            state.eventsFailed = false;
            events.running = true;
        }
        refreshDelay.restart();
    }

    // Preferred defaults are requests. The effective device follows PipeWire.
    function set(kind: string, id: string): string {
        if (kind !== "output" && kind !== "input") return "invalid-kind";
        if (!ready) return "not-ready";
        const output = kind === "output";
        const nodes = output ? state.sinks : state.sources;
        const node = nodes.find(candidate => candidate.name === id);
        if (!node || !state.device(node, output).available) return "unavailable";
        if (output) Pipewire.preferredDefaultAudioSink = node;
        else Pipewire.preferredDefaultAudioSource = node;
        return "";
    }

    QtObject {
        id: state
        property int users: 0
        property int session: 0
        property int requestedSession: -1
        property bool pending: false
        property bool eventsFailed: false
        property string error: ""
        property var ports: []

        readonly property var sinks: Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioSink)
        readonly property var sources: Pipewire.nodes.values.filter(node =>
            node.type === PwNodeType.AudioSource && !node.name.endsWith(".monitor"))

        function portOf(node, output) {
            const route = node.name.match(output ? /__(.+?)__sink$/ : /__(.+?)__source$/)?.[1];
            const prefix = output ? "alsa_output." : "alsa_input.";
            return route ? ports.find(port =>
                node.name.startsWith(prefix + port.card + ".") && port.name.endsWith("] " + route)) : undefined;
        }

        function device(node, output) {
            const port = portOf(node, output);
            const screen = output ? port?.screen || node.description.match(/\[(.+?)\]/)?.[1] : "";
            const name = screen || (output && node.name.includes("Speaker") ? "Speakers"
                : node.nickname || node.description || node.name);
            return { id: node.name, name, available: port?.availability !== "not available" };
        }

        function current(node, nodes, output) {
            return node && nodes.includes(node) ? device(node, output) : null;
        }

        function parsePorts(text) {
            const cards = JSON.parse(text);
            if (!Array.isArray(cards)) throw new Error("Expected a card list");
            const result = [];
            for (const card of cards) {
                if (typeof card?.name !== "string" || !card.name.startsWith("alsa_card.")) continue;
                for (const [name, port] of Object.entries(card.ports ?? {})) {
                    if (!port) continue;
                    result.push({
                        card: card.name.slice("alsa_card.".length), name,
                        availability: port.availability,
                        screen: port.properties?.["device.product.name"] ?? ""
                    });
                }
            }
            return result;
        }
    }

    Timer {
        id: refreshDelay
        interval: 50
        onTriggered: {
            if (state.users === 0) return;
            state.pending = cards.running;
            if (state.pending) return;
            state.requestedSession = state.session;
            cards.running = true;
        }
    }

    Process {
        id: events
        command: ["sh", "-c", "w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "   // ends with a killed shell
            + "exec $w pactl subscribe"]
        environment: ({ LC_ALL: "C" })
        property int activeSession: -1
        onStarted: activeSession = state.session
        stdout: SplitParser {
            onRead: line => {
                if (/^Event '(new|change|remove)' on card #/.test(line)) root.refresh();
            }
        }
        onExited: {
            if (state.users === 0) return;
            if (activeSession !== state.session) events.running = true;
            else state.eventsFailed = true;
        }
    }

    Process {
        id: cards
        command: ["timeout", "2s", "pactl", "-f", "json", "list", "cards"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { id: cardJson }
        onExited: code => {
            if (state.users > 0 && state.requestedSession === state.session) {
                let ports = [];
                let error = code === 0 ? "" : "query";
                if (!error) {
                    try {
                        ports = state.parsePorts(cardJson.text);
                    } catch (_) {
                        error = "format";
                    }
                }
                state.ports = ports;
                state.error = error;
            }
            if (state.pending) root.refresh();
        }
    }
}
