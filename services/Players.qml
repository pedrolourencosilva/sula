pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// The player that the bar and the widgets show: the one playing, or the last one that did. With several playing, the last to begin.
Singleton {
    id: players
    // playerctld only repeats what another player says.
    readonly property var all: Mpris.players.values.filter(p => !p.dbusName.endsWith("playerctld"))
    readonly property var current: all.length === 0 ? null
        : order.map(name => all.find(p => p.dbusName === name)).find(p => p) ?? all.find(p => p.trackTitle !== "") ?? null

    // Their D-Bus names, the last to play first and those playing before the paused. By name, and in a file: a player that leaves the bus
    // for a moment, or a restart of sula, does not give its place to another that is paused
    property var order: []
    function note(player) {
        const sounds = name => all.some(p => p.dbusName === name && p.isPlaying);
        const names = player.isPlaying ? [player.dbusName, ...order.filter(name => name !== player.dbusName)] : order;
        const next = [...names.filter(sounds), ...names.filter(name => !sounds(name))].slice(0, 8);
        if (next.join() === order.join()) return;
        order = next;
        saved.setText(next.join("\n") + "\n");
    }
    FileView {   // goes with the session
        id: saved
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/sula-players"
        blockLoading: true
        printErrors: false
    }
    Instantiator {
        id: watched
        active: false
        model: players.all
        delegate: Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged() { players.note(modelData); }
            Component.onCompleted: players.note(modelData)
        }
    }
    Component.onCompleted: {
        order = saved.text().split("\n").filter(name => name !== "");
        watched.active = true;   // after the file is read
    }
}
