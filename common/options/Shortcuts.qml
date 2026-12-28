pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The keyboard shortcuts of sula: their names, their keys, what they clash with, and their bindings in Hyprland.
Singleton {
    id: root

    readonly property var actions: [
        "volume", "microphone", "brightness", "capslock", "launcher", "clipboard",
        "wallpapers", "control", "network", "media", "calendar", "notices", "settings", "edit",
        "switcher", "switcher-back", "screenshot", "color-picker", "emoji", "lock", "sleep"
    ]
    // What the person sees of them. The others are keys of the keyboard's own (volume, brightness…).
    // In the order they are listed: what is typed in, what reads the screen, windows, menus of the bar, how sula looks, leaving.
    readonly property var names: Object.assign({
        launcher: "Launcher", clipboard: "Clipboard", emoji: "Emoji",
        screenshot: "Screenshot", "color-picker": "Colour picker",
        switcher: "Window switcher", "switcher-back": "Window switcher, back",
        control: "Control centre", notices: "Notifications", calendar: "Calendar", media: "Media", network: "Network",
        settings: "Settings", edit: "Edit bar & widgets", wallpapers: "Wallpapers",
        lock: "Lock screen"
    }, state.canSleep ? { sleep: "Sleep" } : {})
    // The same, in the same order, by group, to be looked at (Cheatsheet)
    readonly property var groups: [
        { name: "Search", ids: ["launcher", "clipboard", "emoji"] },
        { name: "Capture", ids: ["screenshot", "color-picker"] },
        { name: "Windows", ids: ["switcher", "switcher-back"] },
        { name: "Menus", ids: ["control", "notices", "calendar", "media", "network"] },
        { name: "Customise", ids: ["settings", "edit", "wallpapers"] },
        { name: "Session", ids: ["lock", "sleep"] }
    ]
    readonly property var keyNames: ({ space: "Space", return: "Return", tab: "Tab", backspace: "Backspace", print: "Print",
        left: "←", right: "→", up: "↑", down: "↓", prior: "Page up", next: "Page down", home: "Home", end: "End",
        insert: "Insert", delete: "Delete", menu: "Menu", escape: "Esc", period: ".", comma: ",", slash: "/", minus: "-", equal: "=",
        semicolon: ";", apostrophe: "'", grave: "`", backslash: "\\", bracketleft: "[", bracketright: "]" })
    // The keys of an action, as the system has them now: "Super + X". "" when it has none, or when that cannot be told (`unsure`).
    // What was chosen here comes first: the inventory is read before it is applied.
    function keysOf(id) {
        const chosen = assignments.find(a => a.actionId === id && !conflicts[id] && state.applyError === "");
        if (chosen && isNone(chosen)) return "";
        const bind = chosen ? { key: chosen.key, modifiers: modifierNames(chosen.mask) }
            : bindings.find(b => b.actionId === id && !b.inSubmap && b.key !== "");
        return bind ? bind.modifiers.concat([keyNames[bind.key] ?? bind.key.toUpperCase()]).join(" + ") : "";
    }
    function isNone(item) { return item.key === ""; }   // saved as no keys at all
    // No keys were found for it, but there are bindings that do not say what they do: one may be of this action.
    function unsure(id) { return !identifiable && keysOf(id) === "" && !assignments.some(a => a.actionId === id && isNone(a)); }
    readonly property var assignments: Options.stored("shortcuts") || []
    readonly property string snapshot: JSON.stringify(assignments)
    readonly property var conflicts: state.conflicts
    readonly property string applyError: Options.error || SettingsApply.errors.shortcuts || state.applyError
    readonly property var overrideScript: state.script
    onSnapshotChanged: refresh()
    readonly property var bindings: state.bindings
    // Lua can expose a global dispatcher without the target it invokes.
    // Never present an opaque binding as an unassigned shortcut.
    readonly property bool identifiable: ready && !error && !bindings.some(b => b.opaque)
    readonly property bool readable: ready && !error
    readonly property bool ready: state.ready
    readonly property bool busy: state.reading || state.pending || Options.saving
    readonly property string error: state.error

    signal validated(var result)

    readonly property var modifierBits: [
        [Qt.MetaModifier, 64, "Super"], [Qt.ControlModifier, 4, "Ctrl"],
        [Qt.AltModifier, 8, "Alt"], [Qt.ShiftModifier, 1, "Shift"]
    ]
    readonly property var namedKeys: ({
        [Qt.Key_Space]: "space", [Qt.Key_Return]: "return", [Qt.Key_Tab]: "tab",
        [Qt.Key_Backtab]: "tab", [Qt.Key_Backspace]: "backspace",
        [Qt.Key_Insert]: "insert", [Qt.Key_Delete]: "delete",
        [Qt.Key_Home]: "home", [Qt.Key_End]: "end", [Qt.Key_PageUp]: "prior",
        [Qt.Key_PageDown]: "next", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right",
        [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Print]: "print",
        [Qt.Key_Menu]: "menu", [Qt.Key_Period]: "period"
    })

    // The keys sula gives itself the first time it is used (FirstUse), only those that nothing has: the ones most shells and
    // Windows use. A second choice for two that Hyprland's own config takes. The last number is where the key is on the keyboard,
    // for bindings that say that and not a letter. Saved as if they had been chosen: they change and go away in the settings.
    readonly property var firstKeys: [
        ["launcher", "space", 64, 65], ["clipboard", "v", 64, 55], ["clipboard", "v", 65, 55], ["emoji", "period", 64, 60],
        ["control", "a", 64, 38], ["notices", "n", 64, 57], ["media", "m", 64, 58], ["media", "m", 65, 58], ["settings", "i", 64, 31],
        ["switcher", "tab", 8, 23], ["switcher-back", "tab", 9, 23], ["screenshot", "print", 0, 107], ["color-picker", "c", 65, 54],
        ["wallpapers", "w", 65, 25], ["lock", "l", 64, 46]
    ]
    property bool starting: false
    function start() { starting = true; refresh(); }
    function choose(bindings) {   // true once they are saved, which reads it all again
        starting = false;
        if (assignments.length > 0) return false;
        const chosen = [];
        for (const [actionId, key, mask, nativeScanCode] of firstKeys) {
            const item = { actionId, key, mask, nativeScanCode };
            if (chosen.some(other => other.actionId === actionId) || bindings.some(bind => bind.actionId === actionId || matches(bind, item))) continue;
            chosen.push(item);
        }
        return chosen.length > 0 && Options.set("shortcuts", chosen);
    }

    QtObject {
        id: state
        property var bindings: []
        property bool canSleep: true
        property bool ready: false
        property string error: ""
        property bool pending: false
        property bool reading: false
        property int revision: 0
        property int readingRevision: 0
        property var script
        property var candidate: null
        property var conflicts: ({})
        property string applyError: ""
        property bool reconcile: true
        property var proposal: null
        property string previousConflict: ""
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.refresh();
        }
    }

    function refresh() {
        state.candidate = null;
        state.script = undefined;
        state.reconcile = true;
        state.previousConflict = "";
        state.revision++;
        queueRead();
    }

    function reread() {   // once they are applied, with nothing to apply again
        state.revision++;
        queueRead();
    }

    function cancel() {
        state.candidate = null;
        state.proposal = null;
        state.previousConflict = "";
    }

    // Submit a Qt key event. Only accepted requests produce a validated signal.
    function validate(actionId, key, modifiers, nativeScanCode = 0, autoRepeat = false) {
        state.candidate = null;
        if (key === Qt.Key_Escape) {
            cancel();
            return "cancelled";
        }
        if (autoRepeat || [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta,
                Qt.Key_AltGr, Qt.Key_Super_L, Qt.Key_Super_R].includes(key))
            return "ignored";
        if (!actions.includes(actionId)) return reject("invalid-action");
        if (busy) return "busy";
        if (!Number.isInteger(modifiers) || !Number.isInteger(nativeScanCode)
                || nativeScanCode < 0 || nativeScanCode > 65535)
            return reject("unsupported");
        const supported = modifierBits.reduce((mask, entry) => mask | entry[0], 0);
        if (modifiers & ~supported) return reject("unsupported");

        const mask = modifierBits.reduce((mask, entry) =>
            modifiers & entry[0] ? mask | entry[1] : mask, key === Qt.Key_Backtab ? 1 : 0);
        const letter = key >= Qt.Key_A && key <= Qt.Key_Z;
        if ((letter || key === Qt.Key_Period) && !(mask & (64 | 4 | 8))) return reject("needs-modifier");
        const functionKey = key >= Qt.Key_F1 && key <= Qt.Key_F35;
        if (functionKey && key <= Qt.Key_F12 && (mask & 12) === 12)
            return reject("reserved");

        const digit = key >= Qt.Key_0 && key <= Qt.Key_9;
        const name = letter || digit ? String.fromCharCode(key).toLowerCase()
            : functionKey ? "f" + (key - Qt.Key_F1 + 1) : namedKeys[key];
        if (!name) return reject("unsupported");

        state.proposal = { actionId, key: name, mask, nativeScanCode };
        queueRead();
        return "";
    }

    function reject(status) {
        state.previousConflict = "";
        return status;
    }

    function queueRead() {
        state.pending = true;
        Qt.callLater(startRead);
    }

    function startRead() {
        if (state.reading || !state.pending) return;
        state.pending = false;
        state.readingRevision = state.revision;
        state.reading = true;
        reader.running = true;
    }

    function actionFor(row) {
        const global = row.dispatcher === "global" || row.dispatcher === "HL.Dispatcher(global)";
        if (!global) return "";
        for (const id of actions)
            if (row.arg === "sula:" + id || row.description === "sula:" + id) return id;
        return "";
    }

    // Only the most recent free capture may be committed, once.
    function assign() {
        const item = state.candidate;
        if (!item || busy || !supported(item)) return false;
        cancel();
        return Options.set("shortcuts", assignments.filter(x => x.actionId !== item.actionId).concat([item]));
    }

    // Leaves the action with no keys. Those of the user's Hyprland config are only put aside while Sula runs it: `reset` brings them back.
    function clear(actionId) {
        if (busy || !actions.includes(actionId)) return false;
        cancel();
        return Options.set("shortcuts", assignments.filter(x => x.actionId !== actionId)
            .concat([{ actionId, key: "", mask: 0, nativeScanCode: 0 }]));
    }

    function reset(actionId) {
        if (busy || !actions.includes(actionId)) return false;
        cancel();
        const next = assignments.filter(x => x.actionId !== actionId);
        if (next.length === assignments.length) return false;
        return next.length ? Options.set("shortcuts", next) : Options.unset("shortcuts");
    }

    function supported(item) {
        const {actionId, mask, key, nativeScanCode} = item;
        return actions.includes(actionId) && Number.isInteger(mask) && mask >= 0 && mask <= 77
            && !(mask & ~77) && Number.isInteger(nativeScanCode) && nativeScanCode >= 0 && nativeScanCode <= 65535
            && (/^[a-z0-9]$/.test(key) || /^f([1-9]|[12][0-9]|3[0-5])$/.test(key)
                || Object.values(namedKeys).includes(key))
            && (!/^([a-z]|period)$/.test(key) || !!(mask & 76))
            && (!/^f([1-9]|1[0-2])$/.test(key) || (mask & 12) !== 12);
    }

    // The binding of the user's config for an action, in Lua: to take it out, and to put it back as it was. Null when it
    // cannot be told apart: hl.unbind takes all those with its keys, in any submap.
    function aside(bind, bindings) {
        if (bind.inSubmap || bind.universal || bind.catchAll || bind.ignoreModifiers || bind.mask & ~77) return null;
        const twins = bindings.filter(b => b.mask === bind.mask && b.key === bind.key && b.keycode === bind.keycode);
        if (twins.some(b => b.actionId !== bind.actionId || b.inSubmap)) return null;
        const key = bind.key || (bind.keycode > 0 ? "code:" + bind.keycode : "");
        if (!/^[a-z0-9_:]+$/i.test(key)) return null;
        return { chord: modifierNames(bind.mask).concat(key).join(" + "), options: bind.options };
    }
    function luaText(text) {   // nothing of it is read as code
        return '"' + Array.from(text).map(c => /[A-Za-z0-9 ]/.test(c) ? c : "\\u{" + c.codePointAt(0).toString(16) + "}").join("") + '"';
    }

    // Sula's own bindings are known by their Lua handle. Install the replacement before retiring the old one. What the
    // config has for the same action goes aside, or both keys would work.
    function reconcile(bindings) {
        state.reconcile = false;
        const wanted = {};
        const blocked = {};
        const occupied = new Set();
        // What the config has for an action that got other keys, or none: it goes first, as those keys may be of another now
        const leaving = new Map();
        for (const bind of bindings) {
            const item = assignments.find(a => a.actionId === bind.actionId);
            const old = item && (bind.key !== item.key || bind.mask !== item.mask) ? aside(bind, bindings) : null;
            if (old) leaving.set(bind, `put_aside("${bind.actionId}", "${old.chord}", {${old.options}})`);
        }
        const chords = new Set();
        for (const item of assignments) {
            const id = item.actionId;
            if (isNone(item) && actions.includes(id) && !(id in wanted)) { wanted[id] = ""; continue; }
            const chord = modifierNames(item.mask).concat(item.key).join(" + ");
            if (!supported(item) || id in wanted || chords.has(chord)) {
                state.applyError = "unsupported";
                return;
            }
            chords.add(chord);
            wanted[id] = chord;
            const hits = bindings.filter(b => matches(b, item) && !leaving.has(b));
            if (!hits.length) continue;
            occupied.add(id);
            // An existing shortcut for this target already fulfils the request.
            // Never install over it or infer ownership from its description.
            if (hits.length !== 1 || hits[0].actionId !== id || hits[0].inSubmap
                    || hits[0].key !== item.key || hits[0].mask !== item.mask)
                blocked[id] = hits;
        }
        state.applyError = "";
        state.conflicts = blocked;
        const calls = actions.map(id => {
            const chord = wanted[id];
            if (chord === undefined) return `if saved["${id}"] then retire("${id}") end restore("${id}")`;
            if (blocked[id]) return "";
            if (chord === "") return `if saved["${id}"] then retire("${id}") end`;
            return occupied.has(id) ? "" : `install("${id}", "${chord}")`;
        });
        state.script = `
            local function retire(id)
                local old = saved[id]
                if old then
                    assert(old.handle:remove() ~= false)
                end
                saved[id] = nil
            end
            local function install(id, chord)
                local old = saved[id]
                if old and old.chord == chord and old.handle:is_enabled() then return end
                local target = "sula:" .. id
                local handle = assert(hl.bind(chord, hl.dsp.global(target), {description=target}))
                if not handle:is_enabled() then
                    handle:remove()
                    error("inactive shortcut")
                end
                local ok = pcall(retire, id)
                if not ok then
                    handle:remove()
                    error("replacement failed")
                end
                saved[id] = {handle=handle, chord=chord}
            end
            local busy = {${[...chords].map(chord => `["${chord}"]=true`).join(",")}}
            saved.config = saved.config or {}
            local function put_aside(id, chord, options)
                if saved[id] and saved[id].chord == chord then return end   -- Sula's own: install and retire see to it
                hl.unbind(chord)
                saved.config[id] = saved.config[id] or {}
                saved.config[id][chord] = options
            end
            local function restore(id)
                local list = saved.config[id] or {}
                for chord, options in pairs(list) do
                    if not busy[chord] then
                        assert(hl.bind(chord, hl.dsp.global("sula:" .. id), options))
                        list[chord] = nil
                    end
                end
            end
            ${Array.from(leaving.values()).join("\n")}
            ${calls.join("\n")}
        `;
    }

    function modifierNames(mask) {
        return modifierBits.filter(entry => mask & entry[1]).map(entry => entry[2]);
    }

    function binding(row) {
        if (typeof row.key !== "string" || !Number.isInteger(row.modmask)
                || !Number.isInteger(row.keycode) || typeof row.submap !== "string"
                || typeof row.dispatcher !== "string" || typeof row.arg !== "string"
                || (row.has_description === true && typeof row.description !== "string"))
            throw new Error("Invalid binding");

        const key = row.key.toLowerCase();
        if (row.mouse) return null;
        const actionId = actionFor(row);
        return {
            actionId,
            opaque: !actionId && (row.dispatcher === "global" || row.dispatcher === "HL.Dispatcher(global)")
                && !/^[^:\s]+:[^:\s]+$/.test(row.arg),
            owner: actionId || (/^[a-z_]+$/.test(row.dispatcher) ? row.dispatcher
                : /^HL\.Dispatcher\(([a-z_]+)\)$/.exec(row.dispatcher)?.[1] || "external"),
            key: key === "page_up" ? "prior" : key === "page_down" ? "next" : key,
            keycode: row.keycode,
            mask: row.modmask,
            modifiers: modifierNames(row.modmask),
            inSubmap: row.submap !== "" && row.submap !== "default" && row.submap !== "reset",
            universal: row.submap_universal === true,
            catchAll: row.catch_all === true,
            ignoreModifiers: row.ignore_mods === true,
            // To put it back as it was. Only of Sula's own: the others say nothing of themselves
            options: !actionId ? "" : [["locked", "locked"], ["release", "release"], ["repeat", "repeating"], ["longPress", "long_press"], ["non_consuming", "non_consuming"]]
                .filter(pair => row[pair[0]] === true).map(pair => pair[1] + "=true")
                .concat(row.has_description === true ? ["description=" + luaText(row.description)] : []).join(",")
        };
    }

    function matches(bind, proposal) {
        if (bind.mask !== proposal.mask && !bind.ignoreModifiers) return false;
        // A missing physical code cannot rule out a code-only binding.
        return bind.catchAll || bind.key === proposal.key || (bind.keycode > 0
            && (!proposal.nativeScanCode || bind.keycode === proposal.nativeScanCode));
    }

    // With a config in Lua, `hyprctl binds` gives a number for what a global shortcut calls. Hyprland's Lua can tell the name:
    // it is what the dispatcher holds. Only those of sula are read; of the others, that they have one. Nothing is changed.
    // The answer comes as an error, the only text that `eval` returns.
    function look(output, code) {
        let refs = [];
        try {
            if (code === 0 && state.readingRevision === state.revision)
                refs = JSON.parse(output).filter(row => row.dispatcher === "HL.Dispatcher(global)" && /^\d+$/.test(row.arg)).map(row => row.arg);
        } catch (_) {}   // `finish` says so
        if (refs.length === 0) { finish(output, code); return; }
        resolver.found = output;
        resolver.refs = refs;
        resolver.command = ["timeout", "3s", "hyprctl", "eval", `
            local out = {}
            for i, ref in ipairs({${refs.join(",")}}) do
                local call, target = debug.getregistry()[ref], nil
                if type(call) == "function" then _, target = debug.getupvalue(call, 1) end
                if type(target) ~= "string" then target = "" end
                out[i] = target:match("^sula:[%w-]+$") or (target:match("^[^:%s]+:[^:%s]+$") and "other:other") or "?"
            end
            error("sula-globals " .. table.concat(out, " ") .. " end", 0)
        `];
        resolver.running = true;
    }
    function resolved(answer) {
        const names = /sula-globals (.*) end/.exec(answer)?.[1].split(" ") ?? [];
        if (names.length !== resolver.refs.length) return resolver.found;   // an older Hyprland: they stay unknown
        const byRef = {};
        resolver.refs.forEach((ref, i) => { if (names[i] !== "?") byRef[ref] = names[i]; });
        return JSON.stringify(JSON.parse(resolver.found).map(row =>
            row.dispatcher === "HL.Dispatcher(global)" && byRef[row.arg] ? Object.assign(row, { arg: byRef[row.arg] }) : row));
    }

    function finish(output, code) {
        state.reading = false;
        if (state.readingRevision !== state.revision) {
            Qt.callLater(startRead);
            return;
        }

        const proposal = state.proposal;
        state.proposal = null;
        const bindings = [];
        const collisions = [];
        const identities = [];
        let status = "free";
        let error = code === 0 ? "" : "query";
        if (!error) {
            try {
                const rows = JSON.parse(output);
                if (!Array.isArray(rows)) throw new Error("Invalid binding list");
                for (const row of rows) {
                    const bind = binding(row);
                    if (!bind) continue;
                    bindings.push(bind);
                    if (proposal && matches(bind, proposal)) {
                        collisions.push(bind);
                        identities.push(Qt.md5(JSON.stringify(row)));
                    }
                }
            } catch (_) {
                error = "format";
            }
        }
        state.error = error;
        state.ready = !error;
        state.bindings = error ? [] : bindings;

        if (!error && starting && choose(bindings)) return;
        if (!error && state.reconcile) reconcile(bindings);
        if (!proposal) return;
        if (error) {
            status = "unavailable";
            state.previousConflict = "";
        } else if (collisions.length > 0) {
            const signature = JSON.stringify([proposal, identities.sort()]);
            if (collisions.every(b => b.actionId === proposal.actionId && !b.inSubmap && b.key === proposal.key && b.mask === proposal.mask)) status = "same";   // they are its own already
            else status = signature === state.previousConflict ? "conflict-repeated" : "conflict";
            state.previousConflict = signature;
        } else {
            state.previousConflict = "";
        }
        state.candidate = status === "free" ? proposal : null;
        root.validated({ status, actionId: proposal.actionId, key: proposal.key,
            modifiers: modifierNames(proposal.mask), mask: proposal.mask,
            collisions: error ? [] : collisions });
    }

    Process {   // once: some machines cannot
        running: true
        command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanSuspend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim() !== "") state.canSleep = /"(yes|challenge)"/.test(text) }
        stderr: StdioCollector {}
    }
    Process {
        id: reader
        command: ["timeout", "3s", "hyprctl", "-j", "binds"]
        stdout: StdioCollector { id: output }
        stderr: StdioCollector {}
        onExited: code => Qt.callLater(root.look, output.text, code)
    }
    Process {
        id: resolver
        property string found: ""
        property var refs: []
        stdout: StdioCollector { id: targets }
        stderr: StdioCollector {}
        onExited: Qt.callLater(() => root.finish(root.resolved(targets.text), 0))
    }
}
