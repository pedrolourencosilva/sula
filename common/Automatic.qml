pragma Singleton
import QtQuick
import Quickshell

// Automatic (Pedro, 2026-12-22): Light during the day and Dark at night. It chooses the Material as a click would, at
// sunset and sunrise. A choice by hand holds until the next of them, also across a restart: what is kept is the sunset or
// sunrise it holds until. It rests while another Material is chosen.
Singleton {
    id: root

    readonly property bool on: Options.automatic
    readonly property bool applies: Options.material === "light" || Options.material === "dark"
    readonly property bool running: on && applies

    function set(value) { return Options.commit({ automatic: value, automaticUntil: undefined }); }

    readonly property string due: running && Options.ready && !Options.saving && !Options.error && Sun.known
        ? JSON.stringify([Sun.night, Sun.boundary]) : ""
    onDueChanged: Qt.callLater(step)
    Component.onCompleted: Qt.callLater(step)

    function step() {
        if (due === "") return;
        const until = Options.stored("automaticUntil"), next = Sun.boundary ?? 0;
        if (until !== undefined && Math.abs(until - next) < 600000) return;   // the same one, computed again
        if (until === -1) Options.commit({ automaticUntil: next });   // chosen by hand just now
        else Options.setMaterial(Sun.night ? "dark" : "light", next);
    }
}
