pragma Singleton
import Quickshell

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
