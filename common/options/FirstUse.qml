pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Whether sula has never been used here: what the first person to open it finds is not what someone who has it set up
// already gets with an update. Read once, before anything is written. The dock does not count: it is written before the options,
// and a session that ends in between has not been a first use.
Singleton {
    id: first
    readonly property bool fresh: [options, launches, bar].every(file => file.text().trim() === "")
    component Kept: FileView {
        required property string name
        path: Quickshell.env("HOME") + "/.config/sula/" + name
        blockLoading: true
        printErrors: false
    }
    Kept { id: options; name: "options.json" }
    Kept { id: launches; name: "launches" }
    Kept { id: bar; name: "bar-layout.json" }

    // The dock stays open, over the windows, or its marks would look like decoration
    property bool begun: false
    function begin() {
        if (!fresh || begun || !Options.ready) return;
        begun = true;
        Options.set("dockAlwaysOpen", true);
        Options.set("solidTransparency", 1);   // the glass is seen from the start; who already had sula keeps theirs
        Shortcuts.start();
        if (WallpaperFile.path === "") others.running = true;
        welcome();
    }

    // A wallpaper to begin with, when no other program draws one
    Process {
        id: others
        command: ["sh", "-c", "for name in hyprpaper swww-daemon awww-daemon swaybg wpaperd mpvpaper; do pgrep -x -u \"$(id -u)\" $name >/dev/null && exit 1; done; exit 0"]
        onExited: code => { if (code === 0 && WallpaperFile.path === "") WallpaperFile.set(Quickshell.shellPath("assets/wallpapers/night-peaks.jpg")); }
    }

    // The card that says where things are, with the notifications (WelcomeCard). It stays until it is closed, also after a
    // restart, and "Get started" in the launcher brings it back.
    readonly property bool asks: Options.ready && Options.stored("welcome") === true
    readonly property bool welcoming: asks && drawn
    // The glass of these cards (and Telemetry's) is a picture of the screen as it opens: before the wallpaper is there, it kept what was under it
    property bool drawn: false
    property bool heard: false   // from the process that draws the wallpaper (DesktopMenu), a moment before Hyprland shows it
    Timer { interval: first.heard ? 500 : 4000; running: !first.drawn; onTriggered: { if (first.asked === "") first.asked = Hyprland.focusedMonitor?.name ?? ""; first.drawn = true; } }   // 4 s: another program draws it
    property string asked: ""   // the screen it was asked for on, or the one in use as sula starts
    readonly property string screen: (Quickshell.screens.find(one => one.name === asked) ?? Quickshell.screens[0])?.name ?? ""
    function welcome() {
        asked = Hyprland.focusedMonitor?.name ?? "";
        Options.set("welcome", true);
    }
    function close() { Options.unset("welcome"); }
    Component.onCompleted: begin()
    Connections { target: Options; function onReadyChanged() { first.begin(); } }
}
