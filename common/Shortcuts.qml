pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    readonly property var actions: [
        "launcher", "terminal", "close-window", "clipboard", "screenshot",
        "next-workspace", "previous-workspace", "fullscreen", "float-window", "lock"
    ]
    readonly property var bindings: state.bindings
    readonly property bool ready: state.ready
    readonly property bool busy: state.reading || state.pending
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
        [Qt.Key_Menu]: "menu"
    })

    QtObject {
        id: state
        property var bindings: []
        property bool ready: false
        property string error: ""
        property bool pending: false
        property bool reading: false
        property int revision: 0
        property int readingRevision: 0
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
        state.previousConflict = "";
        state.revision++;
        queueRead();
    }

    function cancel() {
        state.proposal = null;
        state.previousConflict = "";
    }

    // Submit a Qt key event. Only accepted requests produce a validated signal.
    function validate(actionId, key, modifiers, nativeScanCode = 0, autoRepeat = false) {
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
        if (letter && !(mask & (64 | 4 | 8))) return reject("needs-modifier");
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
        const dispatcher = row.dispatcher;
        const arg = row.arg;
        const label = row.has_description === true ? row.description.toLowerCase() : "";
        if (dispatcher === "global" || dispatcher === "HL.Dispatcher(global)") {
            const id = /^kyma:(launcher|clipboard|screenshot)$/.exec(arg)?.[1];
            if (id) return id;
            if (dispatcher === "HL.Dispatcher(global)" && /^(launcher|clipboard|screenshot)$/.test(label))
                return label;
        }
        if ((dispatcher === "exec" || dispatcher === "HL.Dispatcher(exec_cmd)") && label === "terminal")
            return "terminal";
        if ((dispatcher === "exec" || dispatcher === "HL.Dispatcher(exec_cmd)") && label === "lock")
            return "lock";
        if (dispatcher === "killactive" || dispatcher === "HL.Dispatcher(close)") return "close-window";
        if (dispatcher === "fullscreen" || dispatcher === "HL.Dispatcher(fullscreen)") return "fullscreen";
        if (dispatcher === "togglefloating" || dispatcher === "HL.Dispatcher(float)") return "float-window";
        if (dispatcher === "workspace") {
            if (/^(r|m|e)?\+1$/.test(arg)) return "next-workspace";
            if (/^(r|m|e)?-1$/.test(arg)) return "previous-workspace";
        }
        return "";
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
        if (row.mouse || row.enabled === false) return null;
        return {
            actionId: actionFor(row),
            key: key === "page_up" ? "prior" : key === "page_down" ? "next" : key,
            keycode: row.keycode,
            mask: row.modmask,
            modifiers: modifierNames(row.modmask),
            inSubmap: row.submap !== "" && row.submap !== "default" && row.submap !== "reset",
            universal: row.submap_universal === true,
            catchAll: row.catch_all === true,
            ignoreModifiers: row.ignore_mods === true
        };
    }

    function matches(bind, proposal) {
        if (bind.inSubmap && !bind.universal) return false;
        if (bind.mask !== proposal.mask && !bind.ignoreModifiers) return false;
        // A missing physical code cannot rule out a code-only binding.
        return bind.catchAll || bind.key === proposal.key || (bind.keycode > 0
            && (!proposal.nativeScanCode || bind.keycode === proposal.nativeScanCode));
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

        if (!proposal) return;
        if (error) {
            status = "unavailable";
            state.previousConflict = "";
        } else if (collisions.length > 0) {
            const signature = JSON.stringify([proposal, identities.sort()]);
            status = signature === state.previousConflict ? "conflict-repeated" : "conflict";
            state.previousConflict = signature;
        } else {
            state.previousConflict = "";
        }
        root.validated({ status, actionId: proposal.actionId, key: proposal.key,
            modifiers: modifierNames(proposal.mask), mask: proposal.mask,
            collisions: error ? [] : collisions });
    }

    Process {
        id: reader
        command: ["timeout", "3s", "hyprctl", "-j", "binds"]
        stdout: StdioCollector { id: output }
        stderr: StdioCollector {}
        onExited: code => Qt.callLater(root.finish, output.text, code)
    }
}
