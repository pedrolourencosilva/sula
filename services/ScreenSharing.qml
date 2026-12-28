pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// XDPH names each portal stream xdph-streaming-<token>. The source is
// running only while consumed. Neither the target nor the consumer matters.
Singleton {
    id: sharing

    readonly property bool available: state.ready
    // The last answer, kept while nobody asks: a page is whole as it opens
    readonly property bool known: state.known         // it was asked, and answered or failed
    readonly property bool supported: state.supported
    readonly property int count: state.count
    readonly property bool active: count > 0
    readonly property string error: state.error

    function acquire(): var {
        state.users++;
        if (!state.monitor && !retry.running) {
            state.attempts = 0;
            state.start();
        }
        let held = true;
        return () => {
            if (!held) return;
            held = false;
            if (--state.users === 0) state.stop();
        };
    }

    QtObject {
        id: state
        property int users: 0
        property int attempts: 0
        property var monitor: null
        property bool ready: false
        property bool known: false
        property bool supported: false
        property int count: 0
        property string error: ""

        function start() {
            attempts++;
            monitor = source.createObject(sharing);
            deadline.start();
            monitor.running = true;
        }

        function stop() {
            retry.stop();
            stable.stop();
            deadline.stop();
            const old = monitor;
            monitor = null;
            if (old) {
                old.running = false;
                old.destroy();
            }
            attempts = 0;
            count = 0;
            ready = false;
            error = "";
        }

        function failed(reason) {
            const tried = attempts;
            stop();
            attempts = tried;
            error = reason;
            supported = false;
            known = true;
            if (users && attempts < 4) retry.start();
        }
    }

    Timer {
        id: deadline
        interval: 4000
        onTriggered: state.failed("timeout")
    }
    Timer {
        // Restore the retry budget after a stable connection, not on
        // every initial snapshot from a repeatedly crashing server.
        id: stable
        interval: 10000
        onTriggered: state.attempts = 1
    }
    Timer {
        id: retry
        interval: 500 * Math.pow(2, state.attempts - 1)
        onTriggered: state.start()
    }

    Component {
        id: source
        Process {
            id: stream
            // Probe once per connection. exec keeps the long-lived monitor
            // directly owned by Quickshell, including on shell reload.
            command: ["sh", "-c",
                "types=$(busctl --user --timeout=2s --auto-start=no get-property " +
                "org.freedesktop.impl.portal.desktop.hyprland /org/freedesktop/portal/desktop " +
                "org.freedesktop.impl.portal.ScreenCast AvailableSourceTypes 2>/dev/null) || exit 42\n" +
                "case \"$types\" in 'u 3'|'u 7') ;; *) exit 42 ;; esac\n" +
                "exec pw-dump -N -m 2>/dev/null"]
            onExited: code => {
                if (state.monitor === stream) state.failed(code === 42 ? "portal" : "pipewire");
            }

            // Keep only classification flags, never device names or metadata.
            property var nodes: ({})
            function update(event) {
                const id = event.id;
                if (!Number.isInteger(id) || id < 0) return;
                const info = event.info;
                if (info === null) {
                    delete nodes[id];
                    return;
                }
                if (event.type !== "PipeWire:Interface:Node" || !info) return;
                const node = nodes[id] ?? {};
                if ("state" in info) node.running = info.state === "running";
                if ("props" in info) {
                    const props = info.props ?? {};
                    const name = props["media.name"];
                    node.capture = props["media.class"] === "Video/Source"
                        && typeof name === "string" && /^xdph-streaming-.+/.test(name);
                }
                nodes[id] = node;
            }

            stdout: SplitParser {
                // In pw-dump's default indentation only the outer array
                // closes at column zero. Commit a whole change set at once.
                splitMarker: "\n]\n"
                onRead: data => {
                    if (state.monitor !== stream) return;
                    try {
                        const events = JSON.parse(data + "]");
                        if (!state.ready && !events.some(e => e.type === "PipeWire:Interface:Core"))
                            throw new Error();
                        for (const event of events) stream.update(event);
                    } catch (_) {
                        state.failed("format");
                        return;
                    }
                    deadline.stop();
                    if (!state.ready && state.attempts > 1) stable.start();
                    state.error = "";
                    state.count = Object.values(stream.nodes).filter(n => n.capture && n.running).length;
                    state.ready = true;
                    state.supported = true;
                    state.known = true;
                }
            }
        }
    }
}
