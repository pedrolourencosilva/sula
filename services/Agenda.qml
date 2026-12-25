pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ics.js" as Ics

// The events of the calendars: read from their addresses, kept, and told to the menus and widgets.
Singleton {
    id: agenda

    readonly property bool configured: state.feeds.length > 0
    readonly property bool ready: state.snapshot !== null && state.readError === ""
    readonly property bool busy: state.edit !== null
    readonly property string error: state.readError || state.editError
    readonly property bool loading: state.pending.length > 0
    readonly property bool failed: state.feeds.some(feed => feed.failed)
    readonly property string absence: loading ? "Loading…" : failed ? "Could not load events" : "Nothing coming up"   // with no event to show
    // Taken out a moment ago, in their place, until forget(): they can still come back
    readonly property var removed: state.taken.map(feed => ({ id: feed.id, name: feed.name, index: feed.index }))
    readonly property var subscriptions: state.feeds.map(feed => ({ id: feed.id, name: feed.name }))

    function between(from, to) {
        return Ics.between([].concat(...state.feeds.map(feed => feed.events)), from, to);
    }

    function refresh() {
        state.requested = true;
        if (!ready) return;
        for (const feed of state.feeds) {
            if (state.pending.includes(feed.id) || Date.now() - feed.loadedAt < 15 * 60000) continue;
            state.pending = [...state.pending, feed.id];
            state.run({ action: "fetch", address: feed.address }, (result) => {
                state.pending = state.pending.filter(id => id !== feed.id);
                const current = state.feeds.find(row => row.id === feed.id);
                if (!current) return;
                const calendar = state.calendar(result);
                state.update(current, calendar ? Object.assign(calendar, { loadedAt: Date.now(), failed: false })
                                                : { failed: true });
            });
        }
    }

    function add(address) {
        if (!ready || busy) return false;
        const normalized = Ics.address(address);
        if (!normalized || state.feeds.some(feed => feed.address === normalized)) {
            state.editError = normalized ? "duplicate" : "invalid";
            return false;
        }
        const snapshot = state.snapshot;
        state.edit = {};
        state.editError = "";
        state.run({ action: "fetch", address: normalized }, (result) => {
            if (!ready || state.snapshot !== snapshot) return state.finish("changed");
            if (result.error) return state.finish(result.error);
            const calendar = state.calendar(result);
            if (!calendar) return state.finish("invalidFeed");
            state.save(normalized, true, calendar);
        });
        return true;
    }

    function remove(id) {
        if (!ready || busy) return false;
        const feed = state.feeds.find(row => row.id === id);
        if (!feed) return false;
        state.edit = {};
        state.editError = "";
        const line = state.snapshot.split("\n").findIndex(text => Ics.address(text) === feed.address);
        state.taken = [...state.taken, Object.assign({}, feed, { index: state.feeds.indexOf(feed) + state.taken.length, line })];
        state.save(feed.address, false, null);
        return true;
    }
    function restore(id) {
        if (!ready || busy) return false;
        const feed = state.taken.find(row => row.id === id);
        if (!feed) return false;
        state.edit = {};
        state.editError = "";
        state.save(feed.address, true, null, feed.line);
        return true;
    }
    function forget() { state.taken = []; }

    QtObject {
        id: state
        property var feeds: []
        property var pending: []
        property var taken: []
        property int nextId: 0
        property var snapshot: null
        property var edit: null
        property bool requested: false
        property string editError: ""
        property string readError: ""
        readonly property string path: Quickshell.env("HOME") + "/.config/sula/calendars"
        readonly property FileView source: FileView {
            path: state.path
            printErrors: false
            watchChanges: true
            onFileChanged: reload()
            onLoaded: state.accept(text())
            onLoadFailed: reason => {
                if (reason === FileViewError.FileNotFound) state.accept("");
                else state.readError = "read";
            }
        }

        function accept(text) {
            const previous = feeds;
            const addresses = [...new Set(text.split("\n").map(Ics.address).filter(Boolean))];
            feeds = addresses.map(address => previous.find(feed => feed.address === address)
                ?? taken.find(feed => feed.address === address)
                ?? { address, id: "calendar-" + (++nextId), name: "", events: [], loadedAt: 0, failed: false });
            if (!edit) settle();
            pending = pending.filter(id => feeds.some(feed => feed.id === id));
            readError = "";
            snapshot = text;
            if (requested && !edit) agenda.refresh();
        }

        function run(input, complete) {
            const job = worker.createObject(state, { input: JSON.stringify(input), complete });
            job.running = true;
        }

        function calendar(result) {
            if (result.error) return null;
            try {
                const calendar = Ics.readCalendar(result.body);
                if (!calendar) return null;
                // Providers can echo the private address in presentation fields.
                calendar.name = calendar.name.replace(/(?:https?|webcals?):\/\/\S+/gi, "").trim();
                for (const event of calendar.events) {
                    if (event.title) {
                        event.title = event.title.replace(/(?:https?|webcals?):\/\/\S+/gi, value =>
                            feeds.some(feed => feed.address === Ics.address(value)) ? "" : value);
                    }
                }
                return calendar;
            } catch (_) {
                return null;
            }
        }

        function update(feed, fields) {
            feeds = feeds.map(row => row.id === feed.id ? Object.assign({}, row, fields) : row);
        }

        function settle() { taken = taken.filter(feed => !feeds.some(row => row.address === feed.address)); }   // back, or never gone
        function finish(reason) {
            editError = reason;
            edit = null;
            settle();
        }

        function save(address, adding, calendar, line = -1) {
            const before = snapshot;
            const lines = before.split("\n");
            if (line >= 0) lines.splice(line, 0, address);   // where it was
            const after = line >= 0 ? lines.join("\n") : adding
                ? before + (before && !before.endsWith("\n") ? "\n" : "") + address + "\n"
                : before.split("\n").filter(line => Ics.address(line) !== address).join("\n");
            run({ action: "save", path, before, after }, result => {
                if (result.error) {
                    if (result.error === "changed") source.reload();
                    return finish(result.error);
                }
                if (snapshot === before) accept(after);
                const feed = feeds.find(row => row.address === address);
                if (calendar && feed) update(feed, Object.assign(calendar, { loadedAt: Date.now(), failed: false }));
                finish("");
                source.reload();
            });
        }
    }

    Component {
        id: worker
        Process {
            property string input
            property var complete
            command: ["/bin/sh", "-c", 'exec timeout --kill-after=1s 15s python3 -I "$1"',
                      "calendar-feed", Quickshell.shellPath("scripts/calendar-feed")]
            stdinEnabled: true
            onStarted: {
                write(input + "\n");
                stdinEnabled = false;
            }
            stdout: StdioCollector { id: output }
            stderr: StdioCollector {}
            onExited: code => {
                let result = { error: code === 124 ? "timeout" : "command" };
                if (code === 0) {
                    try { result = JSON.parse(output.text); } catch (_) {}
                }
                complete(result);
                destroy();
            }
        }
    }
}
