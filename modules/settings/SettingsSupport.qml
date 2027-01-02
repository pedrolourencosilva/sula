import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options
import qs.services
import qs.common.state

// The page and search share the same capability checks. Device subscriptions
// outside the current page live only while a query is being edited.
Scope {
    id: support
    required property bool searching
    property bool pages: true   // it is of the settings, which show all of it; for the launcher, only what it found is asked for
    property var releases: []
    property var asked: ({})
    function stop() {
        for (const release of releases) release();
        releases = [];
        asked = {};
    }
    // Where the system is asked, and which of the names below depend on it
    readonly property var sources: ({
        tools: { start: () => { reader.running = true; }, names: ["Startup apps", "Add an app", "Save screenshots", "Screenshots folder", "Clipboard history", "Open clipboard history",
            "Clear clipboard history", "Wallpaper folder", "App appearance", "App theme", "Lock screen after", "Turn off display after", "Sleep after", "Power & lock"] },
        input: { start: () => InputDevices.acquire(), names: ["Mouse natural scrolling", "Natural scrolling", "Tap to click", "Disable touchpad while typing"] },
        power: { start: () => PowerOptions.acquire(), names: ["Power mode", "Power & lock"] },
        audio: { start: () => AudioDevices.acquire(), names: ["Input device", "Output device"] },
        sharing: { start: () => ScreenSharing.acquire(), names: ["Do not disturb while screen sharing"] },
        night: { start: () => { NightLight.refresh(); }, names: ["Night light", "Colour temperature"] },
        brightness: { start: () => { DisplayBrightness.refresh(); }, names: ["Brightness"] },
        idle: { start: () => { IdleOptions.refresh(); }, names: ["Lock screen after", "Turn off display after", "Sleep after"] },
        about: { start: () => { About.load(); }, names: ["Sula", "Hyprland", "Quickshell", "Kernel", "Graphics"] }
    })
    function want(names) {   // all of them without `names`
        for (const key in sources) {
            if (asked[key] || names && !names.some(name => sources[key].names.includes(name))) continue;
            asked[key] = true;
            const release = sources[key].start();
            if (release) releases = [...releases, release];
        }
    }
    onSearchingChanged: {
        if (!searching) { stop(); return; }
        if (pages) Shortcuts.refresh();
        want();
    }
    Component.onDestruction: { stop(); peeked(); }

    // What some pages show (power, keyboard and mouse, notifications, about) takes a moment to read: read once, when the settings
    // have come in, so that a page is whole as it opens.
    property var peeking: []
    function peeked() { for (const release of peeking) release(); peeking = []; }
    readonly property bool seen: PowerOptions.ready && (InputDevices.ready && InputDevices.hardwareReady || InputDevices.error !== "") && ScreenSharing.known
    onSeenChanged: if (seen) Qt.callLater(peeked)
    function look() { early.restart(); if (reader.running) return; reader.fresh = []; reader.again = true; reader.running = true; }   // the settings come back: apps may have come or gone
    Timer {
        id: early
        interval: 500
        running: support.pages
        onTriggered: {
            if (!IdleOptions.ready) IdleOptions.refresh();
            About.load();   // once for each start of the shell
            if (!support.seen) support.peeking = [PowerOptions.acquire(), InputDevices.acquire(), ScreenSharing.acquire()];
        }
    }

    property var tools: []
    readonly property bool startup: tools.includes("startup")
    readonly property bool history: tools.includes("history")
    readonly property bool folder: tools.includes("folder")
    readonly property bool screenshots: folder && tools.includes("screenshots")
    // sula's own that this machine has, then those of the person's provider, which lists them in the file.
    // Keep the model stable when a switch changes.
    readonly property var ownThemes: ({
        gtk: { name: "GTK apps", note: "Includes Files and Text Editor." },
        qt: { name: "Qt and KDE apps", note: "Reopen apps such as Dolphin and Kate." },
        zathura: { name: "Zathura", note: "Document colours stay the same." }
    })
    readonly property string themeKeys: JSON.stringify(Object.keys(ownThemes).filter(key => tools.includes("theme:" + key))
        .concat(tools.includes("app-theme") ? Object.keys(Wallpapers.themes.document).filter(key =>
            !(key in ownThemes) && typeof Wallpapers.themes.document[key] === "boolean") : []))
    readonly property var themeApps: JSON.parse(themeKeys)
    readonly property var themedApps: themeApps.filter(key => Wallpapers.themes.current[key] === true)
    function themeName(key) {
        return ownThemes[key]?.name ?? (key === "kitty" ? "Kitty" : key === "code" ? "VS Code" : key);
    }
    function themeNote(key) { return Wallpapers.themes.document.notes?.[key] ?? ownThemes[key]?.note ?? ""; }
    readonly property bool themesKnown: tools.includes("themes")   // which apps there are has been read
    readonly property bool hypridle: tools.includes("hypridle")
    readonly property bool idleKnown: tools.includes("idle") && (!hypridle || IdleOptions.ready)
    readonly property bool idle: hypridle && IdleOptions.available
    readonly property bool layouts: KeyboardOptions.available && KeyboardOptions.catalogReady
    readonly property bool touchpad: Object.keys(TouchpadOptions.fields).some(id => TouchpadOptions.available(id))
    readonly property bool power: PowerOptions.profiles.length > 1 || hypridle || ChargeLimit.percent > 0

    Process {
        id: reader
        property bool again: false   // read before: what was known stays until it has all come
        property var fresh: []
        running: support.pages
        command: ["timeout", "5", "sh", "-c", `
            test -x "$HOME/.config/sula/app-theme" && echo app-theme
            python3 "$0" --list 2>/dev/null | sed 's/^/theme:/'
            echo themes
            command -v grim >/dev/null && command -v wl-copy >/dev/null && echo screenshots
            command -v wl-paste >/dev/null && command -v wl-copy >/dev/null && command -v cliphist >/dev/null && echo history
            systemctl --user is-active --quiet xdg-desktop-autostart.target && echo startup
            command -v hypridle >/dev/null && echo hypridle
            echo idle
            python3 -c 'from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.call_sync("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", ("org.freedesktop.portal.FileChooser", "version")), None, Gio.DBusCallFlags.NONE, 1500, None)' && echo folder
        `, Quickshell.shellPath("system/apps/sync")]
        stdout: SplitParser { onRead: data => { if (reader.again) reader.fresh.push(data); else support.tools = support.tools.concat(data); } }
        onExited: if (again) { if (fresh.includes("idle") && JSON.stringify(fresh) !== JSON.stringify(support.tools)) support.tools = fresh; }
            else if (!support.tools.includes("idle")) support.tools = support.tools.concat("idle");   // cut short: no page waits for it
        stderr: StdioCollector {}
    }

    function resolutions(o) {
        return o?.resolutions.find(r => r.width === o.geometry?.width && r.height === o.geometry?.height);
    }
    function scales(o) {
        return (resolutions(o)?.scales ?? []).filter(s =>
            s === o.geometry.scale || [1, 1.25, 1.5, 5 / 3, 2].some(u => Math.abs(s - u) < 0.005));
    }
    function display(key, o) {
        if (!o || Displays.error) return false;
        switch (key) {
        case "Enable display":
            return Displays.outputs.length > 1 && (!o.enabled || Displays.outputs.some(other =>
                other.id !== o.id && other.enabled && !other.mirrorOf));
        case "Mirror built-in display":
            return o.enabled && !o.internal && Displays.outputs.some(other => other.internal && other.enabled);
        case "Brightness": {
            const external = DisplayBrightness.external(o.id);
            return o.enabled && ((external?.available && external.error !== "write") || DisplayBrightness.available(o.id));
        }
        case "Resolution": return o.enabled && o.resolutions.length > 1;
        case "Refresh rate": return o.enabled && (resolutions(o)?.rates.length ?? 0) > 1;
        case "Scale": return o.enabled && scales(o).length > 1;
        case "Rotation": return o.enabled;
        default: return false;
        }
    }

    function available(key) {
        switch (key) {
        case "Power & lock": return power;
        case "Startup apps": case "Add an app": return startup;
        case "Save screenshots": return screenshots;
        case "Screenshots folder": return screenshots && Options.screenshotSave;
        case "Clipboard history": case "Open clipboard history": case "Clear clipboard history": return history;
        case "Wallpaper folder": return folder;
        case "Pointer size": return Accessibility.pointerAvailable;
        case "Glass clarity": return Options.usesGlassClarity;
        case "Transparency": return !Options.usesGlassClarity;
        case "Match wallpaper brightness": return Automatic.applies && Automatic.known;
        case "App appearance": case "App theme": return themeApps.length > 0;
        case "Blur": return false;   // every Material is glass now and blurs by itself; solid, nothing shows through
        case "Dock position": case "Dock background": case "Show Search in the Dock": case "Show window previews on hover": case "Always show the Dock": return Options.dockEnabled;
        case "Make room for the Dock": return Options.dockEnabled && Options.dockAlwaysOpen;
        case "Font": return FontOptions.available && FontOptions.families.length > 0;
        case "Sula": return Updates.packaged !== "" || !!About.sulaRevision;
        case "Hyprland": return !!About.hyprlandVersion;
        case "Quickshell": return !!About.quickshellVersion;
        case "Kernel": return !!About.kernelRelease;
        case "Graphics": return !!About.graphics?.length;
        case "Show popups on": case "Separate wallpaper for each display": return Quickshell.screens.length > 1;
        case "Do not disturb while screen sharing": return ScreenSharing.supported;
        case "Input device": return AudioDevices.inputs.length > 0;
        case "Output device": return AudioDevices.outputs.length > 0;
        case "Interface sounds": case "Notification sound": case "Sound effects volume": return Cove.allowed;
        case "Power mode": return PowerOptions.profiles.length > 1;
        case "Charge limit": return ChargeLimit.percent > 0;
        case "Lock screen after": case "Turn off display after": case "Sleep after": return idle;
        case "Keyboard layouts": case "Add a layout": return layouts;
        case "Keyboard shortcuts": return Shortcuts.readable;
        case "Mouse natural scrolling": return MouseOptions.available;
        case "Natural scrolling": return TouchpadOptions.available("naturalScroll");
        case "Tap to click": return TouchpadOptions.available("tapToClick");
        case "Disable touchpad while typing": return TouchpadOptions.available("disableWhileTyping");
        case "Night light": return NightLight.available;
        case "Colour temperature": return NightLight.available && NightLight.mode !== "off";
        case "Software update": return Updates.found;
        case "New versions": return Updates.packaged === "";
        default: return key.startsWith("Shortcut ") ? Shortcuts.readable : true;
        }
    }
}
