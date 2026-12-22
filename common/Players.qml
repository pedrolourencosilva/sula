pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The player that the bar and the widgets show: the one playing, or the last one that did, until its app closes.
Singleton {
    id: players
    // playerctld only repeats what another player says.
    readonly property var all: Mpris.players.values.filter(p => !p.dbusName.endsWith("playerctld"))
    readonly property var playing: all.find(p => p.isPlaying) ?? null
    property var last: null
    onPlayingChanged: if (playing) last = playing
    Component.onCompleted: if (playing) last = playing
    readonly property var current: playing ?? (all.includes(last) ? last : all.find(p => p.trackTitle !== "") ?? null)
}
