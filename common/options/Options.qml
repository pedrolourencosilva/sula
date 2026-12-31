pragma Singleton
import QtQuick
import Quickshell
import qs.common

// What was chosen in the settings (options.json), read by everything that draws. Each value has its default here.
Singleton {
    readonly property alias ready: file.ready
    readonly property alias saving: file.saving
    readonly property alias error: file.error
    // Reduce transparency: what is drawn is solid, what was chosen stays saved. The
    // `...Chosen` ones are for the settings, which show the choice; everything else draws what follows.
    readonly property bool solid: Accessibility.reduceTransparency
    readonly property string dockChosen: choice("dock")
    readonly property string dock: solid ? "none" : dockChosen
    readonly property bool dockOpenOnFreeScreen: file.document.dockOpenOnFreeScreen !== false
    readonly property bool dockEnabled: choice("dockEnabled")
    readonly property bool dockPreviews: file.document.dockPreviews === true   // the windows of the app under the pointer
    readonly property bool dockAlwaysOpen: file.document.dockAlwaysOpen === true
    // options.json only: the Liquid dock and switcher as black glass with no white, this dark (Theme.liquidDim if unset)
    readonly property real dockTint: typeof file.document.dockTint === "number" ? Math.max(0, Math.min(1, file.document.dockTint)) : -1
    readonly property bool dockMakeRoom: file.document.dockMakeRoom === true   // with it always open, windows end above it
    readonly property string switcherChosen: choice("switcher")
    readonly property string switcher: solid ? "none" : switcherChosen
    readonly property string switcherPreview: choice("switcherPreview")   // the chosen window in the switcher: "none", "thumbnail" or "full" (size)
    readonly property bool dockGlass: dock === "glass" || dock === "shelf"
    readonly property string barStyle: choice("barStyle")
    readonly property string barSide: choice("barSide")     // Place has where they are now
    // Never on the side of the bar: from there it goes to the opposite one.
    readonly property string dockSide: choice("dockSide") !== barSide ? choice("dockSide")
        : ({ top: "bottom", bottom: "top", left: "right", right: "left" })[barSide]
    readonly property bool floatingBar: barStyle === "floating"
    readonly property bool detachedMenus: barStyle !== "connected"
    readonly property int menuOffset: detachedMenus ? Theme.contextPadding : 0
    readonly property string tone: choice("tone")
    readonly property bool liquidChosen: choice("liquid")
    readonly property real transparencyChosen: choice("transparency")
    readonly property bool usesGlassClarity: liquidChosen && !lightChosen
    readonly property real glassClarity: choice("glassClarity")
    readonly property bool blurChosen: choice("blur")
    // Dark and Wallpaper are glass too, the liquid glass made dark or in the wallpaper's colour:
    // drawn by the same glass, so `liquid` is on for every Material; Reduce transparency keeps their solid colours.
    readonly property bool liquid: !solid
    readonly property real transparency: solid ? 0 : usesGlassClarity ? 1 : transparencyChosen
    readonly property bool blur: !solid && blurChosen
    readonly property string settings: choice("settings")
    readonly property string material: lightChosen ? "light" : liquidChosen ? "liquid" : tone
    readonly property bool automatic: choice("automatic")
    // Light: the fourth Material, the liquid glass in Apple's light Regular with dark text. Kept with
    // Reduce transparency, as a solid light colour.
    readonly property bool lightChosen: liquidChosen && choice("light")
    readonly property bool light: lightChosen
    // The optics of the liquid glass (common/hang.frag). Every Material but Liquid sets the first two; under Liquid only
    // options.json can, as no page offers them. The dock has one glass in all of them, lighter in Light; the switcher's has a filter too (BarTone.switcherStain).
    readonly property string materialOptic: light ? "light" : liquidChosen ? "" : tone === "wallpaper" ? "tinted" : "dark"
    readonly property string liquidOptic: materialOptic || choice("liquidOptic")
    readonly property string levelOptic: materialOptic || choice("levelOptic")
    readonly property string dockOptic: light ? "light" : choice("dockOptic")   // "apple": Apple's dock; "light": the same in its light mode; "clear": Apple's Clear
    // How much of the dark behind the light glass keeps: Apple 0.47; 0.75 here, less white.
    // options.json can try others ("lightLift")
    readonly property real lightLift: typeof file.document.lightLift === "number" ? Math.max(0.3, Math.min(0.9, file.document.lightLift)) : 0.75
    // Keep the existing interface-sound binding while callers migrate to Cove.
    readonly property bool sounds: choice("interfaceSounds")
    readonly property bool notificationSounds: choice("notificationSounds")
    readonly property real soundVolume: choice("soundVolume")
    // Recording follows the last successful read or write, never a preview or a pending save.
    readonly property bool clipboardRecording: file.document.clipboardRecording !== false
    // New versions of sula: "off", "notify" or "install". `updateNotices` is what older files say.
    readonly property string updates: stored("updates") ?? (stored("updateNotices") === false ? "off" : defaults.updates)

    readonly property string screenshotFolder: valid("screenshotFolder", file.document.screenshotFolder)
        ? file.document.screenshotFolder : ""
    readonly property bool screenshotSave: file.document.screenshotSave !== false   // scripts/screenshot reads it too

    readonly property var calendarFirstWeekday: valid("calendarFirstWeekday", file.document.calendarFirstWeekday)
        ? file.document.calendarFirstWeekday : undefined

    readonly property var defaults: ({
        dockEnabled: true, dock: "none", dockOpenOnFreeScreen: true, dockAlwaysOpen: false, dockMakeRoom: false, dockPreviews: false, switcher: "none", switcherPreview: "thumbnail", tone: "dark", liquid: false, light: false,
        barStyle: "connected", barSide: "top", dockSide: "bottom", transparency: 1, solidTransparency: 0, glassClarity: 0.5, blur: true,
        settings: "menu", liquidOptic: "regular4soft", levelOptic: "regular4soft", dockOptic: "apple", sounds: true, interfaceSounds: true, notificationSounds: true, soundVolume: 1,
        fontFamily: "", terminalId: "", clipboardRecording: true,
        screenshotFolder: "", screenshotSave: true, calendarFirstWeekday: undefined, updates: "notify", updateNotices: true, updateAnnounced: "", updateLeft: "", updateInstalled: "", updateFailed: "", welcome: false,
        reduceMotion: false, reduceTransparency: false, increaseContrast: false,
        textScale: 1, pointerSize: 24,
        automatic: false, automaticFor: undefined, nightLightMode: "off", nightLightHeld: undefined, nightLightTemperature: 4500, noticeScreen: "",
        noticePosition: "right", noticeDuration: 5, noticeHideText: false, noticeSilencedApps: [],
        noticeQuietWhileSharing: false, keyboardLayouts: undefined,
        shortcuts: undefined, mouseNaturalScroll: undefined, touchpadNaturalScroll: undefined,
        touchpadTapToClick: undefined, touchpadDisableWhileTyping: undefined
    })
    property var previews: ({})

    function valid(key, value) {
        switch (key) {
        case "dock":
        case "switcher": return ["none", "shelf", "glass"].includes(value);
        case "switcherPreview": return ["none", "thumbnail", "full"].includes(value);
        case "barStyle": return ["connected", "detached", "floating"].includes(value);
        case "barSide":
        case "dockSide": return ["top", "bottom", "left", "right"].includes(value);
        case "tone": return value === "wallpaper" || value === "dark";
        case "settings": return value === "menu" || value === "window";
        case "liquidOptic": return ["stock", "regular", "regular4", "regular4soft", "light", "dark", "tinted"].includes(value);
        case "levelOptic": return ["stock", "regular", "clear", "regular4", "regular4soft", "light", "dark", "tinted"].includes(value);
        case "dockOptic": return ["apple", "stock", "clear", "light"].includes(value);
        case "nightLightMode": return ["off", "night", "always"].includes(value);
        case "nightLightHeld":
            return value !== null && typeof value === "object" && typeof value.warm === "boolean" && Number.isFinite(value.until);
        case "nightLightLocation":
            return value !== null && typeof value === "object" && !Array.isArray(value)
                && Number.isFinite(value.latitude) && Math.abs(value.latitude) <= 90
                && Number.isFinite(value.longitude) && Math.abs(value.longitude) <= 180;
        case "automaticFor": return value === "" || typeof value === "string" && value.startsWith("/");
        case "nightLightTemperature": return Number.isInteger(value) && value >= 2500 && value <= 6000;
        case "terminalId": return typeof value === "string" && /^[^/\s\x00-\x1f\x7f]+\.desktop$/.test(value);
        case "calendarFirstWeekday": return Number.isInteger(value) && value >= 0 && value <= 6;
        case "noticeScreen":
            return typeof value === "string" && !/[\x00-\x1f\x7f]/.test(value) && value === value.trim();
        case "updates": return ["off", "notify", "install"].includes(value);
        case "updateInstalled":
        case "updateFailed":
        case "updateLeft": return typeof value === "string" && /^[0-9a-f]{40}$/.test(value);
        case "updateAnnounced": return typeof value === "string" && /^[0-9a-f]{40}:[0-9]{1,9}$/.test(value);
        case "noticePosition": return ["left", "center", "right"].includes(value);
        case "noticeDuration": return [3, 5, 10].includes(value);
        case "textScale": return [0.9, 1, 1.15, 1.3].includes(value);
        case "pointerSize": return [20, 24, 32, 48].includes(value);
        case "shortcuts":
            return Array.isArray(value) && value.length <= 32 && value.every(item =>
                item && typeof item.actionId === "string" && typeof item.key === "string"
                && Number.isInteger(item.mask) && Number.isInteger(item.nativeScanCode));
        case "keyboardLayouts":
            return Array.isArray(value) && value.length > 0 && value.length <= 4
                && value.every(pair => pair && typeof pair.layout === "string"
                    && pair.layout.length > 0 && !/[^A-Za-z0-9_+-]/.test(pair.layout)
                    && typeof pair.variant === "string" && !/[^A-Za-z0-9_+-]/.test(pair.variant));
        case "noticeSilencedApps":
            return Array.isArray(value) && value.every(app => app && typeof app.id === "string"
                && /^(unknown|(?:desktop|name):[^\x00-\x1f\x7f]+)$/.test(app.id)
                && typeof app.name === "string" && app.name.trim() !== "");
        case "screenshotFolder":
            return typeof value === "string" && value.startsWith("/") && !/[\x00-\x1f\x7f]/.test(value);
        case "fontFamily":
            return typeof value === "string" && value.length > 0
                && value === value.trim() && !/[\x00-\x1f\x7f]/.test(value);
        case "glassClarity":
        case "transparency":
        case "soundVolume":
        case "solidTransparency": return typeof value === "number" && value >= 0 && value <= 1;
        case "blur":
        case "mouseNaturalScroll":
        case "touchpadNaturalScroll":
        case "touchpadTapToClick":
        case "touchpadDisableWhileTyping":
        case "dockEnabled":
        case "dockOpenOnFreeScreen":
        case "dockAlwaysOpen":
        case "dockPreviews":
        case "dockMakeRoom":
        case "liquid":
        case "automatic":
        case "light":
        case "clipboardRecording":
        case "screenshotSave":
        case "updateNotices":
        case "welcome":
        case "noticeHideText":
        case "noticeQuietWhileSharing":
        case "reduceMotion":
        case "reduceTransparency":
        case "increaseContrast":
        case "interfaceSounds":
        case "notificationSounds":
        case "sounds": return typeof value === "boolean";
        default: return false;
        }
    }

    function keyFor(name) {
        if (name === "sounds") return "interfaceSounds";
        return name === "transparency" && !liquidChosen ? "solidTransparency" : name;
    }

    function normalize(key, value) {
        return key === "settings" && value === "side" ? "menu" : value;
    }

    function stored(key) {
        const value = normalize(key, file.current[key]);
        if (key === "dock" && value === "wallpaper") return "glass";
        return valid(key, value) ? value : undefined;
    }

    function isSet(name) {
        return stored(keyFor(name)) !== undefined;
    }

    function choice(name) {
        const key = keyFor(name);
        if (key === "interfaceSounds" || key === "notificationSounds")
            return previews[key] ?? stored(key) ?? stored("sounds") ?? defaults[key];
        return previews[key] ?? stored(key) ?? defaults[key];
    }

    function show(name, value) {
        const key = keyFor(name);
        value = normalize(key, value);
        if (!valid(key, value)) return false;
        previews = Object.assign({}, previews, { [key]: value });
        return true;
    }

    function commit(patch) {
        if (!file.save(patch)) return false;
        const previewed = Object.keys(patch).filter(key => previews[key] !== undefined);
        if (previewed.length) {
            const remaining = Object.assign({}, previews);
            for (const key of previewed) delete remaining[key];
            previews = remaining;
        }
        return true;
    }

    // wallpaper: the one it holds for, given by Automatic; "", by hand, for the one there is
    function setMaterial(value, wallpaper = "") {
        const held = automatic ? { automaticFor: wallpaper } : {};
        if (value === "liquid") return commit(Object.assign(held, { liquid: true, light: false }));
        if (value === "light") return commit(Object.assign(held, { liquid: true, light: true }));   // the liquid glass, light
        return valid("tone", value) && commit(Object.assign(held, { tone: value, liquid: false, light: false }));
    }

    function set(name, value) {
        const key = keyFor(name);
        value = normalize(key, value);
        return valid(key, value) && commit({ [key]: value });
    }

    function setUpdates(value) { return valid("updates", value) && commit({ updates: value, updateNotices: undefined }); }

    // Closing it takes "Windows make room" with it: it is only there while the dock stays open
    function setDockAlwaysOpen(value) {
        return commit(value ? { dockAlwaysOpen: true } : { dockAlwaysOpen: false, dockMakeRoom: false });
    }

    // The two at once: choosing the side of the other makes them trade
    function setSides(bar, dock) {
        return valid("barSide", bar) && valid("dockSide", dock) && commit({ barSide: bar, dockSide: dock });
    }

    function unset(name) {
        const key = keyFor(name);
        return Object.prototype.hasOwnProperty.call(defaults, key) && commit({ [key]: undefined });
    }

    function reload() {
        previews = {};
        file.reload();
    }

    ChoicesFile {
        id: file
        path: Quickshell.env("HOME") + "/.config/sula/options.json"
    }
}
