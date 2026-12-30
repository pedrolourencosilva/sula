pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import qs.common
import qs.common.options
import "search.js" as Find

// What sula itself does, for the launcher to find by name: tools and menus that had only a shortcut or an icon in the bar.
// `words` are other names for each, as whole phrases. Those with `late` wait for the launcher to be off the screen: they show or
// read what is on it. `instead` is the settings found with the same words that say no more than the action.
// Nothing that cannot be undone: power has its questions in the control centre, and is only reached there.
Singleton {
    id: actions

    signal pickColour()   // the picker is in shell.qml

    // After the menu that asked for it is off the screen, for what reads it: Hyprland says when it took it away, and the next frame
    // is without it. `now` for the colour picker: Hyprland hears that the window went before it is asked for the picture, on the
    // same connection. Other programs have their own.
    property var next: null
    function soon(run, now) { next = run; gone.interval = now ? 0 : 120; gone.restart(); }   // 120: if it never says
    Timer { id: gone; onTriggered: { const run = actions.next; actions.next = null; run?.(); } }
    Connections {
        target: Hyprland
        enabled: gone.running
        function onRawEvent(event) { if (event.name === "closelayer" && event.data === "sula-menu") { gone.interval = 20; gone.restart(); } }
    }

    // The programs some need, asked for with the first search, and again only while one is missing.
    property var tools: null
    function look() { if (!has("grim", "jq", "wl-copy", "wl-paste", "cliphist") && !finder.running) finder.running = true; }
    Process {
        id: finder
        command: ["sh", "-c", "for tool in grim jq wl-copy wl-paste cliphist; do command -v $tool; done; exit 0"]
        stdout: StdioCollector { onStreamFinished: actions.tools = text.split("\n").map(line => line.replace(/.*\//, "")) }
    }
    function has(...names) { return names.every(name => tools?.includes(name)); }

    readonly property string screen: Hyprland.focusedMonitor?.name ?? ""
    readonly property bool barHere: Menus.bars.some(bar => bar.screen?.name === screen)
    function inBar(key) { return barHere && BarLayout.isPlaced(key) && Arrange.usable(key); }

    readonly property var list: [
        { id: "settings", name: "Open settings", icon: Icons.sula, shortcut: "settings", words: ["settings", "preferences", "options", "sula settings", "control panel"],
            run: () => { if (Settings.windowed) Settings.open = true; else Menus.asked("settings"); } },
        { id: "welcome", name: "Get started", icon: Icons.sula, words: ["welcome", "getting started", "help", "tips", "tour", "introduction", "first steps"],
            run: () => FirstUse.welcome() },
        { id: "shortcuts", name: "Show keyboard shortcuts", icon: Icons.keyboard, words: ["keyboard shortcuts", "shortcuts", "hotkeys", "key bindings", "keybindings", "keybinds", "cheat sheet"],
            can: () => Shortcuts.readable, stays: true, run: () => Cheatsheet.show() },
        { id: "clipboard", name: "Open clipboard history", icon: Icons.clipboard, shortcut: "clipboard", words: ["clipboard", "clipboard history", "copy history", "paste history", "clipboard manager"],
            instead: ["Open clipboard history"], can: () => has("cliphist", "wl-copy", "wl-paste"), stays: true, run: () => Clipboard.toggle() },
        { id: "emoji", name: "Emoji and symbols", icon: Icons.mood, shortcut: "emoji", words: ["emoji", "emojis", "symbols", "emoticons", "smileys", "special characters", "character map"],
            stays: true, run: () => Emoji.toggle() },
        { id: "screenshot", name: "Take a screenshot", icon: Icons.captureRegion, shortcut: "screenshot", words: ["screenshot", "screen shot", "screen capture", "capture region", "capture area", "snip", "snipping tool", "print screen", "grab screen"],
            can: () => has("grim", "wl-copy"), late: true, run: () => Screenshot.toggle() },
        { id: "screen", name: "Capture the entire screen", icon: Icons.captureScreen, words: ["screenshot", "screen capture", "full screenshot", "fullscreen screenshot", "whole screen", "print screen"],
            can: () => has("grim", "wl-copy", "jq"), late: true, run: () => Quickshell.execDetached([Quickshell.shellPath("scripts/screenshot"), "screen"]) },
        { id: "colour", name: "Pick a colour", icon: Icons.colorize, shortcut: "color-picker", words: ["colour picker", "color picker", "pick a color", "colour", "color", "eyedropper", "hex colour", "hex color", "dropper"],
            can: () => has("grim", "wl-copy"), late: true, run: () => pickColour() },
        { id: "calculate", name: "Calculate and convert", icon: Icons.calculate, words: ["calculator", "calculation", "maths", "sums", "percentage", "convert units", "converter", "unit converter", "units", "measurements"],
            stays: true, run: () => Launch.showExamples() },
        { id: "wallpapers", name: "Change wallpaper", icon: Icons.image, shortcut: "wallpapers", words: ["wallpaper", "wallpapers", "background", "desktop background"],
            instead: ["Change wallpaper"], stays: true, run: () => Wallpapers.toggle() },
        { id: "edit", name: "Edit bar & widgets", icon: Icons.tune, shortcut: "edit", words: ["edit desktop", "edit bar and widgets", "edit widgets", "widgets", "add widgets", "desktop widgets", "edit bar", "edit the bar", "customise bar", "customize bar", "customise desktop", "customize desktop", "bar modules", "add module", "remove module", "move icons", "rearrange"],
            can: () => Menus.bars.length > 0, instead: ["Edit bar & widgets"], run: () => Arrange.find("") },
        { id: "control", name: "Open control centre", icon: Icons.widgets, shortcut: "control", words: ["control centre", "control center", "quick settings", "airplane mode", "keep awake", "power off", "power menu", "shut down", "restart", "reboot", "log out", "sign out", "sleep", "lock"],
            can: () => inBar("control"), instead: ["module control"], run: () => Menus.asked("control") },
        { id: "calendar", name: "Open calendar", icon: Icons.calendar, shortcut: "calendar", words: ["calendar", "agenda", "events", "month"],
            can: () => inBar("clock"), run: () => Menus.asked("calendar") },
        { id: "notices", name: "Open notifications", icon: Icons.bell, shortcut: "notices", words: ["notifications", "notification centre", "notification center", "notification history", "alerts"],
            can: () => inBar("notices"), instead: ["module notices"], run: () => Menus.asked("notices") },
        { id: "weather", name: "Weather", icon: Icons.partlyCloudy, words: ["forecast", "weather forecast", "temperature outside", "rain", "city"],
            can: () => inBar("weather"), instead: ["module weather"], run: () => Menus.asked("weather") },
        { id: "network", name: "Networks", icon: Icons.wifi, shortcut: "network", words: ["wifi", "wi-fi", "network", "internet", "ethernet", "connect to wifi", "forget network"],
            can: () => inBar("network"), instead: ["module network"], run: () => Menus.asked("network") },
        { id: "bluetooth", name: "Bluetooth devices", icon: Icons.bluetooth, words: ["bluetooth", "pair", "pair a device", "forget device"],
            can: () => inBar("bluetooth"), instead: ["module bluetooth"], run: () => Menus.asked("bluetooth") },
        { id: "mixer", name: "App volume", icon: Icons.volumeUp, words: ["volume", "mixer", "volume mixer", "audio mixer", "sound mixer", "application volume", "per-app volume", "volume per app"],
            can: () => inBar("sound"), instead: ["App volume"], run: () => Menus.asked("sound") }
    ]
    readonly property var usable: list.filter(action => !action.can || action.can()).map(action => {
        const names = [action.name, ...action.words].map(Find.plain);
        return Object.assign({ phrases: names }, action);
    })
    function keysOf(action) { return action.shortcut ? Shortcuts.keysOf(action.shortcut) : ""; }
}
