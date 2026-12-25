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
    readonly property string family: available && selectedFamily !== "" && !missing
        ? selectedFamily : defaultFamily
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
        property bool pending: false
        property string error: ""

        // env provides an exit status even when fc-list is absent.
        command: ["/usr/bin/env", "fc-list", "--format", "%{family[0]}\\n"]
        stdout: StdioCollector { id: output }

        onExited: (code, status) => {
            if (code === 0 && status === 0) {
                const names = output.text.split("\n").map(name => name.trim());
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
