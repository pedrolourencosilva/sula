pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// The usage statistics, seen from the shell: the choice, the question for who was not asked by the installer, and the moment to
// send. What is sent, and whether it is time, is of scripts/setup/telemetry.py. With no server (system/telemetry/address) none of it shows.
Singleton {
    id: root
    readonly property bool available: server.text().trim() !== ""
    readonly property var choice: typeof file.current.send === "boolean" ? file.current.send : null   // null: never answered
    readonly property bool on: available && choice === true
    // Once, after the welcome card, on a card of its own that stays until it is answered; closed, it is a no
    readonly property bool asks: available && file.ready && choice === null && Options.ready && !FirstUse.asks && FirstUse.drawn

    function set(value) { return file.save({ send: value }); }

    FileView {
        id: server
        path: Quickshell.shellPath("system/telemetry/address")
        blockLoading: true
        printErrors: false
    }
    ChoicesFile {   // `sula telemetry` writes it too
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/telemetry.json"
    }

    // A minute after the start, then four times a day: nearly always it only sees that this week was sent
    Timer {
        property bool first: true
        interval: first ? 60000 : 6 * 3600000
        running: root.on
        repeat: true
        onRunningChanged: if (!running) first = true
        onTriggered: { first = false; send.running = true; }
    }
    Process { id: send; command: ["python3", Quickshell.shellPath("scripts/sula"), "telemetry", "send"] }
}
