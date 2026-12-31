pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The font of sula: the one chosen, or the generic family of the system when it is missing.
Singleton {
    id: root

    // Keep the existing generic family independent of the UI that consumes this choice.
    readonly property string defaultFamily: "sans-serif"
    readonly property list<string> families: inventory.result ?? []
    readonly property string selectedFamily: Options.stored("fontFamily") ?? ""
    readonly property bool missing: available && selectedFamily !== "" && !families.includes(selectedFamily)
    // The chosen one from the first frame, before the list has come: the generic one shown meanwhile stayed open in every window
    readonly property string family: selectedFamily !== "" && !missing
        ? selectedFamily : defaultFamily
    // Those with one drawing for every size: to ask one of them for that of a size opens the font again for each, in each window
    // Before the list has come, as it was the last time (`known`).
    function isFixed(): bool { return available ? inventory.single.includes(family) : known.text().trim() === family; }
    function remember(): void {
        if (!available) return;
        const now = isFixed() ? family : "";
        if (known.text().trim() !== now) known.setText(now);
    }
    onFamilyChanged: remember()
    onAvailableChanged: remember()
    FileView {
        id: known
        path: WallpaperFile.state + "/fixed-font"
        blockLoading: true
        printErrors: false
    }
    readonly property bool available: inventory.result !== null
    readonly property alias busy: inventory.pending
    readonly property string error: inventory.error

    function refresh(): void {
        if (busy) return;
        inventory.pending = true;
        inventory.running = true;
    }

    function setFamily(name: string): bool {
        return available && !busy && families.includes(name) && Options.set("fontFamily", name);
    }

    function reset(): bool {
        return Options.unset("fontFamily");
    }

    Component.onCompleted: refresh()

    Process {
        id: inventory
        property var result: null
        property var single: []
        property bool pending: false
        property string error: ""

        // env provides an exit status even when fc-list is absent.
        command: ["/usr/bin/env", "fc-list", "--format", "%{family[0]}\\t%{variable}\\n"]
        stdout: StdioCollector { id: output }

        onExited: (code, status) => {
            if (code === 0 && status === 0) {
                const lines = output.text.split("\n").map(line => line.split("\t"));
                const names = lines.map(line => line[0].trim());
                const several = new Set(lines.filter(line => line[1] !== "False").map(line => line[0].trim()));
                single = [...new Set(names.filter(name => !several.has(name)))];   // before `result`, which changes the font
                result = [...new Set(names.filter(name => Options.valid("fontFamily", name)))]
                    .sort((left, right) => left.localeCompare(right));
                error = "";
            } else {
                result = null;
                error = "discovery";
            }
            pending = false;
        }
    }
}
