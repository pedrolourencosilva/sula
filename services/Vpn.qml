pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The VPNs saved in NetworkManager. Quickshell does not cover them, so this asks nmcli,
// and only when the network menu opens or something was clicked.
Singleton {
    id: vpn

    property var list: []          // [{ uuid, name, active }]
    property string busy: ""       // uuid being turned on or off
    property string failed: ""     // uuid that could not be
    readonly property var current: list.find(v => v.active) ?? null

    function refresh() { listing.running = true; }

    function toggle(entry) {
        if (busy !== "") return;
        failed = "";
        busy = entry.uuid;
        change.command = ["nmcli", "--wait", "30", "connection", entry.active ? "down" : "up", "uuid", entry.uuid];
        change.running = true;
    }

    Process {
        id: listing
        environment: ({ LC_ALL: "C.UTF-8" })   // "yes", whatever the system's language
        command: ["nmcli", "-t", "-f", "UUID,TYPE,ACTIVE,NAME", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = [];
                for (const line of text.split("\n")) {
                    const [uuid, type, active, ...name] = line.split(":");
                    if (type === "vpn" || type === "wireguard")
                        found.push({ uuid: uuid, active: active === "yes", name: name.join(":").replace(/\\(.)/g, "$1") });
                }
                vpn.list = found;
                if (!change.running) vpn.busy = "";
            }
        }
    }

    Process {
        id: change
        onExited: code => {
            if (code !== 0) vpn.failed = vpn.busy;
            vpn.refresh();
        }
    }
}
