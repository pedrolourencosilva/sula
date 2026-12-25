pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.options
import qs.state

// The layout the keyboard types in. Hyprland says when one changes; only then is it asked for the
// rest. Several keyboards may each be in another: the one that changed last counts.
Singleton {
    id: root

    property string keyboard: ""   // its name in Hyprland
    property var layouts: []       // of { id, code, name }, in the order they were set up
    property int index: 0
    property string activeName: ""
    readonly property bool several: layouts.length > 1
    readonly property string code: layouts[index]?.code ?? ""

    property var known: ({})       // by keyboard: its layouts and the one in use
    property bool chosen: false    // changed from the menu, which shows it by itself
    property string changed: ""    // the keyboard of the last event
    property bool again: false

    Component.onCompleted: read()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") root.changed = event.data.split(",")[0];
            else if (event.name !== "configreloaded") return;
            Qt.callLater(root.read);   // one event for each keyboard
        }
    }

    function read() {
        if (devices.running) again = true;
        else devices.running = true;
    }

    // Of two layouts of the same language the variant is told too: "US" and "US intl" (Pedro, 2026-12-23).
    function described(keyboard) {
        const codes = keyboard.layout.split(",").map(code => code.trim());
        const variants = keyboard.variant.split(",").map(variant => variant.trim());
        return codes.map((code, i) => {
            const variant = variants[i] ?? "";
            const twin = variant !== "" && codes.indexOf(code) !== codes.lastIndexOf(code);
            return { id: KeyboardOptions.layoutId(code, variant), code: code.toUpperCase() + (twin ? " " + variant.slice(0, 10) : "") };
        });
    }
    function nameOf(i) {
        return KeyboardOptions.catalogById[layouts[i]?.id]?.name ?? (i === index ? activeName : layouts[i]?.code ?? "");
    }

    function accept(keyboards) {
        const before = known, now = {};
        let turned = false;   // to another of the same layouts: not a new keyboard, nor new settings
        for (const one of keyboards) {
            now[one.name] = { set: one.layout + "/" + one.variant, index: one.active_layout_index };
            const old = before[one.name];
            if (old && old.set === now[one.name].set && old.index !== one.active_layout_index) turned = true;
        }
        known = now;
        const many = one => one?.layout.includes(",");
        const by = name => keyboards.find(one => one.name === name && many(one));
        const one = by(changed) ?? by(keyboard) ?? keyboards.find(k => k.main && many(k)) ?? keyboards.find(many);
        const found = one ? described(one) : [];
        if (JSON.stringify(found) !== JSON.stringify(layouts)) layouts = found;
        keyboard = one?.name ?? "";
        index = one?.active_layout_index ?? 0;
        activeName = one?.active_keymap ?? "";
        if (turned && !chosen && several) Levels.show("layout");
        chosen = false;
    }

    // On every keyboard with the same layouts, or two of them would be left apart.
    function choose(i) {
        if (i === index || i < 0 || i >= layouts.length) return;
        const set = known[keyboard]?.set;
        const names = Object.keys(known).filter(name => known[name].set === set);
        chosen = true;
        Quickshell.execDetached(["hyprctl", "--batch", names.map(name => "switchxkblayout " + name + " " + i).join(" ; ")]);
    }

    Process {
        id: devices
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.accept(JSON.parse(text).keyboards); } catch (_) {}
            }
        }
        onExited: if (root.again) { root.again = false; Qt.callLater(root.read); }
    }
}
