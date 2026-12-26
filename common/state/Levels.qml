pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.common
import qs.services

// Which level is on show after a key or the wheel changed it, and on which screen.
// The change itself is made by others; this only shows it.
Singleton {
    id: levels
    property string kind: ""         // "volume", "microphone", "brightness", "capslock" or "layout"
    property string screenName: ""   // "" = nothing on show

    function show(what) {
        if (what === "volume" || what === "brightness" || what === "microphone") Cove.level();
        kind = what;
        screenName = Hyprland.focusedMonitor?.name ?? "";
        hide.restart();
    }

    // Caps Lock: only Hyprland knows whether it is on, so it is asked after the key. Shows
    // only a change: the key may be doing something else (a Ctrl, for example).
    property bool capsLock: false
    function checkCapsLock() { devices.running = true; }
    Process {
        id: devices
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const main = JSON.parse(text).keyboards.find(k => k.main);
                if (!main || main.capsLock === levels.capsLock) return;
                levels.capsLock = main.capsLock;
                levels.show("capslock");
            }
        }
    }

    Timer { id: hide; interval: Theme.levelTime; onTriggered: levels.screenName = "" }
}
