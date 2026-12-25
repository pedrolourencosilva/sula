pragma Singleton
import QtQuick
import Quickshell
import qs.common

// Automatic (Pedro, 2026-12-23): Light over a light wallpaper and Dark over a dark one. It chooses the Material as a click
// would, when the wallpaper has changed (BarTone waits for its fade). A choice by hand holds until the next wallpaper, also across a restart: what is
// kept is the wallpaper it holds for. It rests while another Material is chosen.
Singleton {
    id: root

    readonly property bool on: Options.automatic
    readonly property bool applies: Options.material === "light" || Options.material === "dark"
    readonly property bool running: on && applies
    readonly property bool known: BarTone.measured !== ""   // not without ImageMagick
    // How light a wallpaper has to be, from 0 to 100 as the eye sees it: under it are nights and dusks, over it the scenes by day
    readonly property bool light: BarTone.lightness >= 45

    function set(value) { return Options.commit({ automatic: value, automaticFor: undefined }); }

    readonly property string due: running && Options.ready && !Options.saving && !Options.error && known
        ? JSON.stringify([light, BarTone.measured]) : ""
    onDueChanged: Qt.callLater(step)
    Component.onCompleted: Qt.callLater(step)

    function step() {
        if (due === "") return;
        const held = Options.stored("automaticFor"), now = BarTone.measured;
        if (held === now) return;
        if (held === "") Options.commit({ automaticFor: now });   // chosen by hand just now
        else Options.setMaterial(light ? "light" : "dark", now);
    }
}
