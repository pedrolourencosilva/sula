import QtQuick
import Quickshell
import qs.common

// What the settings hold: the pages, what is in each and which of it this machine has. The search in the settings
// and the launcher (after ">") find it here; neither has a list of its own. Nothing is asked of the system
// until something is searched for.
Scope {
    id: index
    property alias searching: capabilities.searching
    property var output: null   // the display the page shows, if it is in sight
    readonly property alias support: capabilities
    SettingsSupport { id: capabilities; searching: false }

    readonly property var pages: [
        { id: "general", name: "General", icon: Icons.tune },
        { id: "accessibility", name: "Accessibility", icon: Icons.eye },
        { id: "appearance", name: "Appearance", icon: Icons.palette, groupStart: true },
        { id: "bar-dock", name: "Bar & Dock", icon: Icons.widgets },
        { id: "notifications", name: "Notifications", icon: Icons.bell },
        { id: "displays", name: "Displays", icon: Icons.computer, groupStart: true },
        { id: "sound", name: "Sound", icon: Icons.volumeUp },
        { id: "input", name: "Keyboard & mouse", icon: Icons.keyboard },
        { id: "power", name: "Power & lock", icon: Icons.lock },
        { id: "about", name: "About", icon: Icons.sula, groupStart: true }
    ]

    // The pages and what is in them, by the name written there. A line with the same name as another has its own
    // `key`, given here after its words.
    readonly property var findable: {
        if (!searching) return [];
        const list = pages.filter(p => p.id !== "power" || capabilities.power).map(p => ({ id: p.name, name: p.name, page: p.id, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, section, name, icon, words, key, card) => {
            const id = key ?? name;
            if (!capabilities.available(id)) return;
            let connector = "";
            if (page === "displays" && section !== "Night light") {
                const fits = o => capabilities.display(id, o);
                const preferred = output ?? Displays.focusedOutput;
                const found = fits(preferred) ? preferred : Displays.outputs.find(fits);
                if (!found) return;
                connector = found.connector;
            }
            const category = pages.find(p => p.id === page).name;
            list.push({
                id: id, connector: connector, name: name, page: page, card: card, icon: icon,
                genericName: section ? category + " · " + section : category,
                keywords: words.split(" ")
            });
        };
        add("appearance", "", "Material", Icons.palette, "color colour liquid glass dark solid tone theme tint");
        add("appearance", "Bar and menus", "Bar style", Icons.apps, "connected detached floating transparent strip layout");
        add("appearance", "Bar and menus", "Glass clarity", Icons.opacity, "frosted clear transparency opacity blur diffusion soft see through");
        add("appearance", "Bar and menus", "Transparency", Icons.opacity, "opacity solid clear see through glass");
        add("appearance", "Bar and menus", "Blur", Icons.apps, "glass soft background");
        add("appearance", "Text", "Font", Icons.text, "type letters family");
        add("general", "Startup", "Startup apps", Icons.launch, "autostart login startup");
        add("general", "", "Open settings as", Icons.tune, "window menu");
        add("general", "Calendar", "Calendars", Icons.calendar, "events agenda ical");
        add("general", "Screenshots", "Save screenshots", Icons.save, "captures pictures clipboard copy file");
        add("general", "Screenshots", "Screenshots folder", Icons.folder, "captures pictures");
        add("general", "Clipboard", "Clear clipboard history", Icons.clear, "history delete copy");
        add("general", "Clipboard", "Clipboard history", Icons.file, "keep copy paste");
        add("accessibility", "", "Text size", Icons.text, "large small font");
        add("accessibility", "", "Pointer size", Icons.mouse, "cursor size");
        add("accessibility", "Effects", "Reduce motion", Icons.motion, "animations");
        add("accessibility", "Effects", "Reduce transparency", Icons.opacity, "solid glass");
        add("accessibility", "Effects", "Increase contrast", Icons.brightness, "text edges");
        add("bar-dock", "", "Edit desktop", Icons.tune, "bar modules pieces move widgets clock calendar music system stats add remove join");
        add("bar-dock", "Bar", "Bar position", Icons.tune, "side top bottom left right vertical edge panel");
        add("bar-dock", "Dock", "Show the Dock", Icons.apps, "enable dock show hide turn off disable remove");
        add("bar-dock", "Dock", "Dock position", Icons.tune, "side top bottom left right vertical edge");
        add("bar-dock", "Dock", "Dock background", Icons.widgets, "icons glass tall shelf", "Dock background");
        add("bar-dock", "Dock", "Always show the Dock", Icons.pin, "dock hide auto keep visible");
        add("bar-dock", "Dock", "Make room for the Dock", Icons.makeRoom, "screen space reserve push room keep windows clear of the dock");
        add("bar-dock", "", "Switcher background", Icons.apps, "window switcher alt tab super");
        add("displays", "Arrangement", "Mirror built-in display", Icons.devices, "monitor duplicate");
        add("displays", "Arrangement", "Enable display", Icons.power, "monitor off");
        add("displays", "Selected display", "Brightness", Icons.brightness, "light backlight");
        add("displays", "Selected display", "Resolution", Icons.computer, "pixels monitor");
        add("displays", "Selected display", "Refresh rate", Icons.speed, "hertz hz");
        add("displays", "Selected display", "Scale", Icons.scale, "size zoom");
        add("displays", "", "Rotation", Icons.devices, "portrait turn");
        add("displays", "Night light", "Night light", Icons.nightLight, "warm blue evening schedule");
        add("displays", "Night light", "Colour temperature", Icons.temperature, "night colour temperature");
        add("appearance", "Wallpaper", "Change wallpaper", Icons.image, "background image picture");
        add("appearance", "Wallpaper", "Change wallpaper automatically", Icons.renew, "rotation rotate hourly daily shuffle change automatically");
        add("appearance", "Wallpaper", "Wallpaper options", Icons.tune, "pictures background");
        add("appearance", "Wallpaper", "Wallpaper folder", Icons.folder, "wallpapers pictures", "Wallpaper folder", "Wallpaper options");
        add("appearance", "Wallpaper", "Fade between wallpapers", Icons.motion, "transition animation background", "Fade between wallpapers", "Wallpaper options");
        add("appearance", "Wallpaper", "Separate wallpaper for each display", Icons.computer, "monitor separate screen different wallpaper per display", "Separate wallpaper for each display", "Wallpaper options");
        for (const app of capabilities.themeApps)
            add("appearance", "App appearance", capabilities.themeName(app), Icons.apps,
                "material theme " + (app === "kitty" ? "terminal" : app === "code" ? "editor" : ""), "app-theme-" + app, "App appearance");
        add("appearance", "", "Match wallpaper brightness", Icons.brightness, "automatic light dark mode theme");
        add("appearance", "", "App appearance", Icons.apps, "applications material theme colours");
        add("appearance", "App appearance", "Theme", Icons.palette, "apps applications light dark wallpaper follow", "App theme", "App appearance");
        add("appearance", "Wallpaper", "Wallpaper colours in apps", Icons.palette, "colors matugen theme follow", "Wallpaper colours in apps", "Wallpaper options");
        add("notifications", "", "Popup position", Icons.bell, "position left right centre popup");
        add("notifications", "Popups", "Show popups on", Icons.computer, "display screen monitor");
        add("notifications", "Popups", "Hide popups after", Icons.clock, "duration time seconds");
        add("notifications", "Popups", "Hide notification previews", Icons.eyeOff, "private privacy content");
        add("notifications", "Interruptions", "Do not disturb", Icons.bellOff, "silence quiet");
        add("notifications", "Interruptions", "Do not disturb while screen sharing", Icons.screenShare, "silence presentation mirroring");
        add("notifications", "Interruptions", "App notifications", Icons.apps, "silence mute");
        add("notifications", "Sula", "Update notifications", Icons.update, "updates version new");
        add("sound", "Devices", "Output device", Icons.speaker, "speakers headphones");
        add("sound", "Devices", "Input device", Icons.microphone, "microphone");
        add("sound", "Sound effects", "Interface sounds", Icons.volumeUp, "audio clicks mute cove");
        add("sound", "Sound effects", "Notification sound", Icons.bell, "audio chime");
        add("sound", "Sound effects", "Sound effects volume", Icons.volumeDown, "sounds loudness");
        add("power", "Power", "Power mode", Icons.speed, "profile performance battery saver");
        add("power", "When inactive", "Lock screen after", Icons.lock, "idle timeout");
        add("power", "When inactive", "Turn off display after", Icons.computer, "idle timeout dpms");
        add("power", "When inactive", "Sleep after", Icons.sleep, "suspend idle");
        add("power", "Battery", "Charge limit", Icons.batteryLimit, "battery limit health");
        add("input", "Keyboard", "Keyboard layouts", Icons.globe, "language keys");
        add("input", "Keyboard", "Keyboard shortcuts", Icons.keyboard, "keys bindings");
        add("input", "Keyboard layouts", "Add a layout", Icons.globe, "language keys", "Add a layout", "Keyboard layouts");
        add("input", "Mouse", "Natural scrolling", Icons.scrolling, "mouse wheel direction", "Mouse natural scrolling");
        add("input", "Touchpad", "Natural scrolling", Icons.scrolling, "touchpad direction");
        add("input", "Touchpad", "Tap to click", Icons.tap, "tap");
        add("input", "Touchpad", "Disable touchpad while typing", Icons.keyboard, "palm disable while typing");
        add("general", "Calendar", "Week starts on", Icons.week, "calendar monday sunday");
        add("general", "Startup apps", "Add an app", Icons.launch, "autostart login", "Add an app", "Startup apps");
        add("general", "Calendar", "Add a calendar", Icons.calendar, "ical events", "Add a calendar", "Calendars");
        add("general", "Clipboard", "Clear history", Icons.clear, "delete copy history", "Clear history", "Clear clipboard history");
        add("about", "", "Software update", Icons.update, "update install version check new", "Software update");
        for (const name of ["Sula", "Hyprland", "Quickshell", "Kernel", "Graphics"])
            add("about", "System", name, Icons.computer, "system revision version");
        return list;
    }

    // What the launcher turns on and off by itself: what only its page can explain, or ask to confirm (a display), is not here.
    readonly property var switches: ({
        "Reduce motion": { on: () => Accessibility.reduceMotion, set: value => Accessibility.setReduceMotion(value) },
        "Reduce transparency": { on: () => Accessibility.reduceTransparency, set: value => Accessibility.setReduceTransparency(value) },
        "Increase contrast": { on: () => Accessibility.increaseContrast, set: value => Accessibility.setIncreaseContrast(value) },
        "Match wallpaper brightness": { on: () => Automatic.on, set: value => Automatic.set(value) },
        "Show the Dock": { on: () => Options.dockEnabled, set: value => Options.set("dockEnabled", value) },
        "Always show the Dock": { on: () => Options.dockAlwaysOpen, set: value => Options.setDockAlwaysOpen(value) },
        "Make room for the Dock": { on: () => Options.dockMakeRoom, set: value => Options.set("dockMakeRoom", value) },
        "Save screenshots": { on: () => Options.screenshotSave, set: value => Options.set("screenshotSave", value) },
        "Clipboard history": { on: () => Options.clipboardRecording, set: value => Clipboard.setRecording(value) },
        "Mouse natural scrolling": { on: () => MouseOptions.naturalScroll === true, set: value => MouseOptions.setNaturalScroll(value) },
        "Natural scrolling": touchpad("naturalScroll"),
        "Tap to click": touchpad("tapToClick"),
        "Disable touchpad while typing": touchpad("disableWhileTyping"),
        "Hide notification previews": { on: () => Notices.popupHideText, set: value => Notices.setPopupHideText(value) },
        "Do not disturb": { on: () => Notices.quiet, set: value => Notices.setQuiet(value) },
        "Do not disturb while screen sharing": { on: () => Notices.quietWhileSharing, set: value => Notices.setQuietWhileSharing(value) },
        "Update notifications": { on: () => Updates.enabled, set: value => Updates.setEnabled(value) },
        "Interface sounds": { on: () => Cove.interfaceSounds, set: value => Cove.setInterfaceSounds(value) },
        "Notification sound": { on: () => Cove.notificationSounds, set: value => Cove.setNotificationSounds(value) },
        "Fade between wallpapers": { on: () => WallpaperFile.transition !== "none", set: value => WallpaperFile.setOption("transition", value ? "fade" : "none") },
        "Separate wallpaper for each display": { on: () => WallpaperFile.perDisplay, set: value => WallpaperFile.setPerDisplay(value) },
        "Wallpaper colours in apps": { on: () => WallpaperFile.colors, set: value => WallpaperFile.setOption("colors", value) },
        // Its page has three choices: on is the one it had last, or at night
        "Night light": { on: () => NightLight.mode !== "off", set: value => {
            if (!value) index.nightMode = NightLight.mode;
            NightLight.setMode(value ? index.nightMode : "off");
        } }
    })
    property string nightMode: "night"
    function touchpad(field) { return { on: () => TouchpadOptions.value(field) === true, set: value => TouchpadOptions.set(field, value) }; }
    function switchOf(id) {
        const app = /^app-theme-(.+)$/.exec(id)?.[1];
        return app ? { on: () => Wallpapers.themes.current[app] === true, set: value => Wallpapers.themes.save({ [app]: value }) }
            : switches[id] ?? null;
    }
}
