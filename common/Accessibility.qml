pragma Singleton
import Quickshell

Singleton {
    readonly property bool reduceMotion: Options.stored("reduceMotion") ?? Options.defaults.reduceMotion
    readonly property bool reduceTransparency: Options.stored("reduceTransparency") ?? Options.defaults.reduceTransparency
    readonly property bool increaseContrast: Options.stored("increaseContrast") ?? Options.defaults.increaseContrast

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
