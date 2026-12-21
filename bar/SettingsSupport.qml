import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// The page and search share the same capability checks. Device subscriptions
// outside the current page live only while a query is being edited.
Scope {
    id: support
    required property bool searching
    property var releases: []
    function stop() {
        for (const release of releases) release();
        releases = [];
    }
    onSearchingChanged: {
        if (!searching) { stop(); return; }
        releases = [InputDevices.acquire(), PowerOptions.acquire(), AudioDevices.acquire(), ScreenSharing.acquire()];
        NightLight.refresh();
        DisplayBrightness.refresh();
        IdleOptions.refresh();
        Shortcuts.refresh();
        About.load();
    }
    Component.onDestruction: stop()

    property var tools: []
    readonly property bool startup: tools.includes("startup")
    readonly property bool history: tools.includes("history")
    readonly property bool folder: tools.includes("folder")
    readonly property bool screenshots: folder && tools.includes("screenshots")
    readonly property bool colors: tools.includes("colors")
    readonly property bool idle: tools.includes("idle") && IdleOptions.configured && !IdleOptions.error
    readonly property bool layouts: KeyboardOptions.available && KeyboardOptions.catalogReady
    readonly property bool touchpad: Object.keys(TouchpadOptions.fields).some(id => TouchpadOptions.available(id))
    readonly property bool power: PowerOptions.profiles.length > 1 || idle || ChargeLimit.percent > 0

    Process {
        running: true
        command: ["timeout", "5", "sh", "-c", `
            command -v matugen >/dev/null && test -r "\${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml" && echo colors
            command -v grim >/dev/null && command -v wl-copy >/dev/null && echo screenshots
            command -v wl-paste >/dev/null && command -v wl-copy >/dev/null && command -v cliphist >/dev/null && echo history
            systemctl --user is-active --quiet xdg-desktop-autostart.target && echo startup
            systemctl --user is-active --quiet hypridle.service && echo idle
            python3 -c 'from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.call_sync("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", ("org.freedesktop.portal.FileChooser", "version")), None, Gio.DBusCallFlags.NONE, 1500, None)' && echo folder
        `]
        stdout: SplitParser { onRead: data => support.tools = support.tools.concat(data) }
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
        case "Startup apps": case "Add an app": return startup;
        case "Screenshots folder": return screenshots;
        case "Keep clipboard history": case "Clear clipboard history": case "Clear history": return history;
        case "Wallpaper folder": return folder;
        case "Wallpaper colours in apps": return colors;
        case "Pointer size": return Accessibility.pointerAvailable;
        case "Glass clarity": return Options.usesGlassClarity;
        case "Transparency": return !Options.usesGlassClarity;
        case "Blur": return false;   // every Material is glass now and blurs by itself (2026-12-21); solid, nothing shows through
        case "Reserve screen space": return Options.dockAlwaysOpen;
        case "Font": return FontOptions.available && FontOptions.families.length > 0;
        case "Sula": return !!About.sulaRevision;
        case "Hyprland": return !!About.hyprlandVersion;
        case "Quickshell": return !!About.quickshellVersion;
        case "Kernel": return !!About.kernelRelease;
        case "Graphics": return !!About.graphics?.length;
        case "Popup display": case "Wallpaper per display": return Quickshell.screens.length > 1;
        case "Do not disturb while sharing": return Notices.sharingAvailable;
        case "Input device": return AudioDevices.inputs.length > 0;
        case "Output device": return AudioDevices.outputs.length > 0;
        case "Interface sounds": case "Notification sound": case "Sound effects volume": return Cove.allowed;
        case "Power profile": return PowerOptions.profiles.length > 1;
        case "Battery charge limit": return ChargeLimit.percent > 0;
        case "Lock screen after": case "Turn off display after": case "Sleep after": return idle;
        case "Keyboard layouts": case "Add a layout": return layouts;
        case "Keyboard shortcuts": return Shortcuts.identifiable;
        case "Mouse natural scrolling": return MouseOptions.available;
        case "Natural scrolling": return TouchpadOptions.available("naturalScroll");
        case "Tap to click": return TouchpadOptions.available("tapToClick");
        case "Disable while typing": return TouchpadOptions.available("disableWhileTyping");
        case "Night light": case "Colour temperature": return NightLight.available;
        default: return true;
        }
    }
}
