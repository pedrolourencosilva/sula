import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.modules.bar
import qs.common
import qs.modules.dock
import qs.modules.launcher
import qs.modules.menus
import qs.modules.notices
import qs.common.options
import qs.modules.screenshot
import qs.services
import qs.modules.settings
import qs.common.state
import qs.modules.widgets

// Start with: qs -c sula
ShellRoot {
    // The screens with a bar, one name per line. Without the file, all of them.
    FileView {
        id: chosen
        path: Quickshell.env("HOME") + "/.config/sula/screens"
        blockLoading: true
        printErrors: false
    }
    readonly property var names: chosen.text().split("\n").map(name => name.trim()).filter(name => name)

    Variants {
        model: Quickshell.screens.filter(screen => names.length === 0 || names.includes(screen.name))
        Bar {}
    }
    Binding { target: Dock; property: "screens"; value: Quickshell.screens.map(screen => screen.name).filter(name => names.length === 0 || names.includes(name)) }
    Variants {   // on the screen of the pointer, and on the one it left until it is out
        model: Place.dockHere ? Quickshell.screens.filter(screen => Dock.homes.includes(screen.name)) : []
        DockWindow {}
    }

    Variants {   // the widgets on the desktop, one window each: none without widgets
        model: Quickshell.screens
        WidgetDesktop {}
    }
    DesktopMenu {}

    readonly property var firstUse: FirstUse   // before anything is written
    Binding { target: Updates; property: "held"; value: Arrange.editing || Sketch.open || Screenshot.shown }
    readonly property var telemetry: Telemetry   // sends once a week, if the person said yes
    readonly property var cove: Cove   // listen for Bluetooth audio connections even with the menus closed
    readonly property var prompt: Prompt   // hears from the password prompt, for its sounds
    readonly property var bluetooth: BluetoothLink   // devices may ask to pair with the menus closed
    readonly property var clipboard: Clipboard   // from the start, to record what is copied
    readonly property var settingsApply: SettingsApply   // keep runtime overrides active with settings closed
    readonly property var nightLight: NightLight   // restore explicit night light choices with settings closed
    readonly property var automatic: Automatic   // Light and Dark by the wallpaper, with settings closed
    readonly property var displayBrightness: DisplayBrightness   // follow the laptop's brightness; other screens are asked in Settings
    readonly property var keyLayout: KeyLayout   // a change made with a shortcut shows even with the module out of the bar
    readonly property var glassPaper: GlassPaper   // read before the first menu opens
    readonly property var wallpapers: Wallpapers   // and to draw the wallpaper
    Timer {   // the first change of Material starts at once: its shaders are compiled before, by a process of its own that ends
        running: !Options.solid
        interval: 5000   // the start itself is over
        onTriggered: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("warm.qml")])
    }

    // The volume and brightness keys: Hyprland changes the level and calls these to show it.
    Shortcut { name: "volume" }
    Shortcut { name: "microphone" }
    Shortcut { name: "brightness" }
    // On release: Caps Lock only goes off when its key is let go.
    GlobalShortcut { appid: "sula"; name: "capslock"; onReleased: Levels.checkCapsLock() }
    component Shortcut: GlobalShortcut {
        appid: "sula"
        onPressed: Levels.show(name)
    }
    GlobalShortcut { appid: "sula"; name: "launcher"; onPressed: Launch.toggle() }
    GlobalShortcut { appid: "sula"; name: "clipboard"; onPressed: Clipboard.toggle() }
    GlobalShortcut { appid: "sula"; name: "emoji"; onPressed: Emoji.toggle() }
    GlobalShortcut { appid: "sula"; name: "wallpapers"; onPressed: Wallpapers.toggle() }
    // The menus of the bar, on the focused screen.
    MenuShortcut { name: "control" }
    MenuShortcut { name: "network" }
    MenuShortcut { name: "media" }
    MenuShortcut { name: "calendar" }
    MenuShortcut { name: "notices" }
    MenuShortcut { name: "settings" }
    GlobalShortcut {   // the same key again is Done
        appid: "sula"; name: "edit"
        onPressed: {
            if (Arrange.editing) { Arrange.stop(); return; }
            if (Screenshot.shown || Sketch.open || colorPicker.open) return;
            Launch.close();
            Arrange.find("");
        }
    }
    // The window switcher
    GlobalShortcut { appid: "sula"; name: "switcher"; onPressed: Switcher.next(1, true) }
    GlobalShortcut { appid: "sula"; name: "switcher-back"; onPressed: Switcher.next(-1, true) }
    SwitcherWindow {}
    SettingsWindow {}
    OpenSpring { id: confirmation; target: Displays.confirming ? 1 : 0 }
    Variants {
        model: Displays.confirming || confirmation.value > 0.001 ? Quickshell.screens : []
        DisplayConfirmation { progress: confirmation.value }
    }
    // Print: a region of the frozen screens to the clipboard
    GlobalShortcut { appid: "sula"; name: "screenshot"; onPressed: if (!colorPicker.open && !Sketch.open) Screenshot.toggle() }
    GlobalShortcut { appid: "sula"; name: "lock"; onPressed: Quickshell.execDetached(["loginctl", "lock-session"]) }   // hypridle decides what locks
    GlobalShortcut { appid: "sula"; name: "sleep"; onPressed: Quickshell.execDetached(["systemctl", "suspend"]) }   // hypridle locks first
    ScreenshotWindow {}
    ShotPins {}      // the ones pinned over the windows
    ShotBackdrop {}  // under the two below: first, so that it is stacked first
    ShotPreview {}   // what was taken, in a corner
    ShotEditor {}    // and drawing on it
    GlobalShortcut { appid: "sula"; name: "color-picker"; onPressed: if (!Screenshot.shown && !Sketch.open) colorPicker.toggle() }
    ColorPicker { id: colorPicker }
    Connections {
        target: Actions
        function onPickColour() { if (!Screenshot.shown && !Sketch.open) colorPicker.toggle(); }
    }
    component MenuShortcut: GlobalShortcut {
        appid: "sula"
        onPressed: Menus.asked(name)
    }

    Variants {   // where there is a bar, it has its own
        model: Quickshell.screens.filter(screen => names.length > 0 && !names.includes(screen.name))
        Scope {
            id: bare
            required property var modelData
            LevelPopup { screen: bare.modelData }
            NoticePopup { screen: bare.modelData }
            Launcher { screen: bare.modelData }
        }
    }
}
