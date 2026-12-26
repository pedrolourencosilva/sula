pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.services
import "search.js" as Find

// The clipboard history: records what is copied, and finds, copies, pins and deletes it.
// cliphist keeps it, in two files: what was copied, and what is pinned. It is read only
// when it opens, and forgotten when it closes. Shares the launcher's field and glass.
Singleton {
    id: clipboard

    readonly property string folder: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/sula"
    readonly property string pictures: Quickshell.env("XDG_RUNTIME_DIR") + "/sula-clipboard"   // in memory, while open
    readonly property int limit: 200

    property string query: ""
    property var entries: []
    property var results: []
    property int selected: 0
    property int unfolded: -1
    property bool missing: false   // the programs it needs
    readonly property var current: results[selected] ?? null
    readonly property string completion: ""
    readonly property bool open: Launch.open && Launch.mode === "clipboard"

    signal removed(int index)   // the rows below move up

    // Opening

    property bool wanted: false
    property bool refreshPending: false
    function toggle() {
        if (open || wanted) {
            wanted = false;
            if (open) Launch.close();
            return;
        }
        wanted = true;   // once read, so that the glass opens at its size
        next();
    }
    function forget() {
        if (open) return;
        unfolded = -1;
        selected = 0;
        entries = [];
        results = [];
        Quickshell.execDetached(["rm", "-rf", "--", pictures]);
    }
    Component.onCompleted: forget()   // what a crash may have left

    Process {
        id: lister
        command: ["sh", "-c", `
            for program in cliphist wl-copy wl-paste; do command -v $program >/dev/null || exit 127; done
            for name in pinned clipboard; do
                cliphist -db-path "$1/$name" -preview-width 500 list 2>/dev/null | sed "s/^/$name /"
            done
            exit 0
        `, "sh", clipboard.folder]
        stdout: StdioCollector { id: listed }
        onExited: code => {
            clipboard.missing = code === 127;
            if (clipboard.jobs.length > 0) {
                clipboard.refreshPending = clipboard.open;
            } else if (clipboard.wanted) {
                clipboard.wanted = false;
                clipboard.query = "";
                clipboard.entries = clipboard.read(listed.text);
                clipboard.update();
                Launch.show("clipboard");
            } else if (clipboard.open) {
                clipboard.entries = clipboard.read(listed.text);
                clipboard.unfolded = -1;
                clipboard.filter();
            }
            clipboard.next();
        }
    }

    function read(text) {
        const found = [];
        const byPreview = new Map();   // pinned and copied again: only the pin shows
        for (const line of text.split("\n")) {
            const parts = line.match(/^(pinned|clipboard) (\d+)\t(.*)$/);
            if (!parts) continue;
            const place = { file: parts[1], id: parts[2] };
            const same = byPreview.get(parts[3]);
            if (same) { same.places.push(place); continue; }
            const entry = Object.assign({ key: parts[1] + "-" + parts[2], places: [place], pinned: parts[1] === "pinned" }, describe(parts[3]));
            byPreview.set(parts[3], entry);
            found.push(entry);
        }
        return found;
    }
    // What an entry is, from the one line cliphist gives of it.
    function describe(text) {
        const image = text.match(/^\[\[ binary data .* (\w+) (\d+)x(\d+) \]\]$/);
        if (image) return { kind: "image", title: "Image", detail: image[2] + " × " + image[3], width: +image[2], height: +image[3],
            type: "image/" + (image[1] === "jpg" ? "jpeg" : image[1]), words: "image" };
        if (/^RIFF.*WEBP/.test(text)) return { kind: "image", title: "Image", detail: "", width: 0, height: 0, type: "image/webp", words: "image" };
        const result = { kind: "text", title: text, detail: "", type: "text/plain", words: Find.plain(text), glyph: Icons.text };
        if (/^https?:\/\/\S+$/i.test(text)) return Object.assign(result, { title: text.replace(/^https?:\/\/(www\.)?/i, "").replace(/\/$/, ""), glyph: Icons.globe });
        if (/^file:\/\/\S+$/.test(text)) return Object.assign(result, { glyph: Icons.file });
        const color = readColor(text);
        return color ? Object.assign(result, { kind: "color", color: color }) : result;
    }
    function readColor(text) {
        const hex = text.match(/^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
        if (hex) {
            const full = hex[1].length < 6 ? hex[1].replace(/./g, "$&$&") : hex[1];
            return "#" + full.slice(6) + full.slice(0, 6);   // Qt wants the alpha first
        }
        const rgb = text.match(/^rgba?\(\s*(\d{1,3})[\s,]+(\d{1,3})[\s,]+(\d{1,3})(?:\s*[,\/]\s*([\d.]+)(%?))?\s*\)$/i);
        if (!rgb) return "";
        const alpha = rgb[4] === undefined ? 1 : rgb[4] / (rgb[5] ? 100 : 1);
        return String(Qt.rgba(rgb[1] / 255, rgb[2] / 255, rgb[3] / 255, Math.min(1, alpha)));
    }

    // Searching

    function type(text) {
        if (text === query) return;
        query = text;
        update();
    }
    function update() {
        unfolded = -1;
        selected = 0;
        filter();
    }
    function filter() {
        const parts = Find.plain(query).split(/\s+/).filter(p => p);
        const found = entries.filter(e => parts.every(p => e.words.includes(p)));
        results = missing ? [{ kind: "none", key: "", title: "Clipboard history needs cliphist and wl-clipboard", glyph: Icons.warning }]
            : found.length > 0 ? found
            : [{ kind: "none", key: "", title: query.trim() ? "No results" : "Nothing copied yet", glyph: query.trim() ? Icons.search : Icons.text }];
        selected = Math.max(0, Math.min(selected, results.length - 1));
    }

    // Choosing

    signal offered()   // the Menu key: the menu of the one selected
    function offer() { if (current && current.kind !== "none") offered(); }
    function canUnfold(entry) { return entry?.kind === "text" || entry?.kind === "image"; }
    function unfold() { if (canUnfold(current)) unfolded = selected; }
    function fold() { unfolded = -1; }
    property bool keyed: false   // while the keyboard moves it (see Launch)
    function move(step) {
        keyed = true;
        select(Math.max(0, Math.min(results.length - 1, selected + step)));
        keyed = false;
    }
    function select(index) {
        if (index !== selected) unfolded = -1;
        selected = index;
    }
    function chooseEntry(entry, paste) {
        const at = results.indexOf(entry);
        if (at < 0) return;   // gone meanwhile
        select(at);
        choose(paste);
    }
    // Copies it; with `paste`, also sends the keys that paste to the window in use.
    function choose(paste) {
        const entry = current;
        if (!entry || entry.kind === "none") return;
        Cove.tap();
        Launch.close();
        copier.paste = paste === true;
        copier.exec(["sh", "-c", `cliphist -db-path "$1" decode "$2" | wl-copy --type "$3" >/dev/null 2>&1`,
            "sh", path(entry.places[0]), entry.places[0].id, entry.type]);
    }
    Process {
        id: copier
        property bool paste: false
        onExited: code => { if (paste && code === 0) paster.restart(); }
    }
    function paste() { paster.restart(); }   // what was just copied: also for the emoji
    Timer {   // once the window has the keyboard back
        id: paster
        interval: 150
        onTriggered: {
            const window = ToplevelManager.activeToplevel;
            if (!window || Launch.open) return;
            const app = DesktopEntries.heuristicLookup(window.appId);
            const keys = app?.categories?.includes("TerminalEmulator") ? "CTRL SHIFT" : "CTRL";
            Quickshell.execDetached(["hyprctl", "eval", `
                local window = hl.get_active_window()
                if window then hl.dispatch(hl.dsp.send_shortcut({ mods = "${keys}", key = "v", window = "address:" .. window.address })) end
            `]);
        }
    }

    // Changing

    function path(place) { return folder + "/" + place.file; }
    function remove(entry) {
        const index = results.indexOf(entry);
        if (clearBusy || index < 0 || entry.kind === "none") return;
        for (const place of entry.places)
            run([`printf '%s\\t\\n' "$2" | cliphist -db-path "$1" delete`, path(place), place.id]);
        entries = entries.filter(e => e !== entry);
        unfolded = -1;
        filter();
        removed(index);
    }
    readonly property bool clearBusy: clearPending
    readonly property string clearError: lastClearError
    property bool clearPending: false
    property string lastClearError: ""
    signal clearFinished(bool success)

    function clear(): bool {
        if (clearBusy) return false;
        clearPending = true;
        lastClearError = "";
        run([`rm -f -- "$1" 2>/dev/null`, folder + "/clipboard"], true, true);
        return true;
    }

    function finishClear(success: bool) {
        if (success) {
            entries = entries.filter(e => e.pinned).map(e => Object.assign({}, e, {
                places: e.places.filter(p => p.file === "pinned")
            }));
            if (open) update();
        }
        lastClearError = success ? "" : "clear";
        clearPending = false;
        clearFinished(success);
    }
    // Goes to the other file, so the list is read again to know its new number there.
    function pin(entry) {
        if (clearBusy) return;
        const from = entry.pinned ? "pinned" : "clipboard", to = entry.pinned ? "clipboard" : "pinned";
        const place = entry.places[0];
        run([`umask 077
            cliphist -db-path "$1" decode "$2" | cliphist -db-path "$3" -max-items ${limit} -max-dedupe-search ${limit} store || exit
            printf '%s\\t\\n' "$2" | cliphist -db-path "$1" delete`, folder + "/" + from, place.id, folder + "/" + to], true);
    }
    // Keep reads and edits in order so an in-flight list cannot bring back cleared rows.
    property var jobs: []
    function run(job, reload, clearsHistory) {
        jobs = [...jobs, { job, reload: reload === true, clearsHistory: clearsHistory === true }];
        next();
    }
    function next() {
        if (worker.active || lister.running) return;
        if (jobs.length > 0) {
            worker.active = jobs[0];
            jobs = jobs.slice(1);
            const [script, ...args] = worker.active.job;
            worker.exec(["sh", "-c", script, "sh", ...args]);
        } else {
            const shouldList = wanted || (open && refreshPending);
            refreshPending = false;
            if (shouldList) lister.running = true;
        }
    }
    Process {
        id: worker
        property var active: null
        onExited: (code, status) => {
            const success = code === 0 && status === 0;
            if (active.reload && (success || !active.clearsHistory) && clipboard.open)
                clipboard.refreshPending = true;
            if (active.clearsHistory) clipboard.finishClear(success);
            active = null;
            clipboard.next();
        }
    }

    // Recording. wl-paste waits for copies and gives them to cliphist, unless a password manager
    // marked them as secret. Only those with state "data": on "clear", cliphist would delete the
    // last entry. What was already copied when it starts is left out, or it would bring back
    // something deleted. What is offered as text and as image (cells of a spreadsheet) is text.
    readonly property bool recording: Options.ready && Options.clipboardRecording
    function setRecording(enabled: bool): bool {
        return Options.set("clipboardRecording", enabled);
    }

    readonly property string record: `
        [ "$CLIPBOARD_STATE" = data ] && [ $(($(date +%s) - $3)) -ge 2 ] || exit 0
        types=$(wl-paste --list-types 2>/dev/null)
        case $types in *text/plain*|*UTF8_STRING*) kind=text ;; *image/*) kind=image ;; *) kind=text ;; esac
        [ "$kind" = "$1" ] || exit 0
        umask 077
        mkdir -p "$2" && exec cliphist -db-path "$2/clipboard" -max-items ${limit} -max-dedupe-search ${limit} store
    `
    Recorder { kind: "text" }
    Recorder { kind: "image" }
    component Recorder: Process {
        id: recorder
        required property string kind
        readonly property bool enabled: clipboard.recording
        property int tries: 0
        property bool stopping: false
        onEnabledChanged: {
            if (enabled) {
                if (!stopping) running = true;
            } else {
                again.stop();
                tries = 0;
                stopping = stopping || running;
                running = false;
            }
        }
        // It ends when sula does, even in a crash.
        command: ["sh", "-c", `
            for program in cliphist wl-copy wl-paste; do command -v $program >/dev/null || exit 127; done
            set -- wl-paste --type "$1" --watch sh -c "$3" sh "$1" "$2" "$(date +%s)"
            command -v setpriv >/dev/null && exec setpriv --pdeathsig TERM "$@"
            exec "$@"
        `, "sh", kind, clipboard.folder, clipboard.record]
        onExited: code => {
            if (stopping) {
                stopping = false;
                if (enabled) running = true;
                return;
            }
            if (!enabled) return;
            if (code === 127 || tries >= 5) return;   // not installed
            tries++;
            again.start();
        }
        property Timer again: Timer {
            interval: 5000
            onTriggered: if (recorder.enabled) recorder.running = true
        }
    }
}
