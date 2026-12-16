pragma Singleton
import QtQuick
import Quickshell

// The colours of text, icons and highlights on the bar and what hangs from it: those of Theme, or the dark ones of the
// light mode (Options.light), and between the two while it changes. They are also used on glass that stays dark (the dock,
// right click menus, the settings in a window), so each item asks by where it is: what is inside an item with
// `property bool paper: true` is on the glass that gets light. With the light mode off, it costs nothing.
Singleton {
    id: ink
    readonly property bool on: Options.light && Options.liquid && BarTone.flows
    readonly property real day: Math.max(0, Math.min(1, dawn.value))
    readonly property bool near: on || dawn.value > 0
    Spring { id: dawn; target: ink.on ? 1 : 0 }

    readonly property color text: mix(Theme.text, Theme.paperText)
    readonly property color dimmed: mix(Theme.dimmed, Theme.paperDimmed)
    readonly property color disabled: mix(Theme.disabled, Theme.paperDisabled)
    readonly property color highlight: mix(Theme.highlight, Theme.paperHighlight)
    readonly property color outline: mix(Theme.outline, Theme.paperOutline)
    readonly property color hairline: mix(Theme.hairline, Theme.paperHairline)
    readonly property color inverse: mix(Theme.inverse, Theme.paper)
    readonly property color alert: mix(Theme.alert, Theme.paperAlert)

    function mix(a, b) { return Qt.rgba(a.r + (b.r - a.r) * day, a.g + (b.g - a.g) * day, a.b + (b.b - a.b) * day, a.a + (b.a - a.a) * day); }
    function of(item) {
        if (!near) return Theme;
        for (let i = item; i; i = i.parent) if (i.paper !== undefined) return i.paper ? ink : Theme;
        return Theme;
    }
}
