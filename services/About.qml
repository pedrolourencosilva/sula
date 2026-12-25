pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// What the About page tells of the machine and of the programs sula runs on.
Scope {
    id: root

    readonly property var sulaRevision: revision.value
    readonly property var hyprlandVersion: compositor.value
    readonly property var quickshellVersion: runtime.value
    readonly property var kernelRelease: kernel.value
    readonly property var graphics: pci.value
    readonly property bool busy: requested && !ready
    readonly property bool ready: requested && revision.done && compositor.done
                                  && runtime.done && kernel.done && pci.done
    property bool requested: false

    function load(): bool {
        if (requested)
            return false;
        requested = true;
        return true;
    }

    component Probe: Process {
        required property var argv
        required property var parse
        property var value: null
        property bool done: false

        command: ["timeout", "--kill-after=1s", "3s"].concat(argv)
        running: root.requested && !done
        stdout: StdioCollector { id: output }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (code === 0 && status === 0)
                value = parse(output.text.trim());
            done = true;
        }
    }

    // "Cezanne [Radeon Vega Series / Radeon Vega Mobile Series] [1638]": what it is sold as, else the name of the chip
    function named(device) {
        const name = device.replace(/\s*\[[0-9a-f]{4}\]$/i, "");
        return (/\[([^\]]+)\]$/.exec(name)?.[1] ?? name).split(" / ")[0];
    }

    Probe {
        id: revision
        argv: ["git", "--git-dir", Quickshell.shellPath(".git"),
                    "rev-parse", "--verify", "HEAD^{commit}"]
        parse: text => /^(?:[0-9a-f]{40}|[0-9a-f]{64})$/.test(text) ? text : null
    }

    Probe {
        id: compositor
        argv: ["hyprctl", "-j", "version"]
        parse: text => {
            try {
                const info = JSON.parse(text);
                for (const entry of [info?.version, info?.tag]) {
                    if (typeof entry === "string" && /^v?\d+\.\d+[^\s]*$/.test(entry))
                        return entry;
                }
            } catch (_) {
                // Older or unavailable IPC may return plain text.
            }
            return null;
        }
    }

    Probe {
        id: runtime
        // Query the binary running this shell, even after a package upgrade.
        argv: ["/proc/" + Quickshell.processId + "/exe", "--version"]
        parse: text => /^Quickshell\s+(\d+\.\d+[^\s(]*)/.exec(text)?.[1] ?? null
    }

    Probe {
        id: kernel
        argv: ["uname", "-r"]
        parse: text => /^\d+\.\d+\S*$/.test(text) ? text : null
    }

    Probe {
        id: pci
        argv: ["lspci", "-vmm", "-nn"]
        environment: ({ LC_ALL: "C" })
        parse: text => {
            const devices = [];
            for (const block of text.split(/\r?\n\s*\r?\n/)) {
                const slot = /^Slot:\s+([^\s]+)$/m.exec(block)?.[1];
                const kind = /^Class:\s+[^\r\n]*\[03[0-9a-f]{2}\]$/mi.test(block);
                const vendor = /^Vendor:[ \t]+([^\r\n]+)$/m.exec(block)?.[1];
                const device = /^Device:[ \t]+([^\r\n]+)$/m.exec(block)?.[1];
                if (slot && kind && vendor && device)
                    devices.push({ slot, vendor, device: named(device) });
            }
            return devices;
        }
    }
}
