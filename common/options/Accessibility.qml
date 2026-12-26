pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the Accessibility page sets: motion, transparency, contrast, and the size of text and pointer.
Singleton {
    readonly property bool reduceMotion: Options.stored("reduceMotion") ?? Options.defaults.reduceMotion
    readonly property bool reduceTransparency: Options.stored("reduceTransparency") ?? Options.defaults.reduceTransparency
    readonly property bool increaseContrast: Options.stored("increaseContrast") ?? Options.defaults.increaseContrast
    readonly property real textScale: Options.stored("textScale") ?? Options.defaults.textScale
    readonly property int pointerSize: storedPointerSize ?? Options.defaults.pointerSize
    readonly property bool pointerAvailable: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        && cursorTheme.length > 0 && !/^-|[\s\x00-\x1f\x7f]/.test(cursorTheme)
    readonly property bool pointerAffectsRunningApps: false

    readonly property string cursorTheme: Quickshell.env("HYPRCURSOR_THEME") || Quickshell.env("XCURSOR_THEME") || ""
    readonly property int defaultClientPointerSize: startupSize("XCURSOR_SIZE", 24)
    readonly property int defaultPointerSize: startupSize("HYPRCURSOR_SIZE", defaultClientPointerSize)
    readonly property var storedPointerSize: Options.stored("pointerSize")
    readonly property bool pointerDefault: pointerSize === Options.defaults.pointerSize
    readonly property var pointerOverride: pointerAvailable && (storedPointerSize !== undefined || restorePointer)
        ? ({
            beforeEval: ["hyprctl", "setcursor", cursorTheme, String(pointerDefault ? defaultPointerSize : pointerSize)],
            script: 'hl.env("XCURSOR_SIZE", "' + (pointerDefault ? defaultClientPointerSize : pointerSize) + '")'
        })
        : undefined

    // Many pointer themes have nothing under 24 (Adwaita): there, 20 would change nothing. Read when the settings ask.
    property bool pointerSmaller: false
    function lookAtPointer() { if (pointerAvailable) sizes.running = true; }
    readonly property Process sizes: Process {
        id: sizes
        command: ["python3", "-I", "-c", `
import os, struct, sys
home = os.path.expanduser("~")
data = os.environ.get("XDG_DATA_HOME") or home + "/.local/share"
places = [data + "/icons", home + "/.icons"] + [d + "/icons" for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")]
for place in places:
    folder = os.path.join(place, sys.argv[1])
    if os.path.exists(folder + "/manifest.hl"):
        print("yes"); break
    try:
        with open(folder + "/cursors/left_ptr", "rb") as file: head = file.read(4096)
        count = struct.unpack_from("<I", head, 12)[0]
        entries = [struct.unpack_from("<III", head, 16 + 12 * i) for i in range(count)]
    except (OSError, struct.error): continue
    if any(kind == 0xfffd0002 and 18 <= size <= 22 for kind, size, _ in entries): print("yes")
    break
`, cursorTheme]
        stdout: StdioCollector { onStreamFinished: pointerSmaller = text.trim() === "yes" }
    }

    // Restore the startup size if an external edit removes an active choice.
    property bool restorePointer: false
    onStoredPointerSizeChanged: {
        if (storedPointerSize !== undefined && storedPointerSize !== Options.defaults.pointerSize)
            restorePointer = true;
    }

    function startupSize(name: string, fallback: int): int {
        const value = Number(Quickshell.env(name));
        return Number.isInteger(value) && value > 0 && value <= 2147483647 ? value : fallback;
    }

    function setTextScale(scale: var): bool {
        return Options.set("textScale", scale);
    }

    function setPointerSize(size: var): bool {
        return pointerAvailable && Options.set("pointerSize", size);
    }

    function setReduceMotion(enabled: var): bool {
        return Options.set("reduceMotion", enabled);
    }

    function setReduceTransparency(enabled: var): bool {
        return Options.set("reduceTransparency", enabled);
    }

    function setIncreaseContrast(enabled: var): bool {
        return Options.set("increaseContrast", enabled);
    }
}
