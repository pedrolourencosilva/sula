import QtQuick
import Quickshell.Services.Mpris
import qs.common

// The track playing. While paused it stays, faded, until the app closes.
BarItem {
    id: media
    required property MenuHost menus

    // playerctld only repeats what another player says.
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith("playerctld"))
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    property var last: null
    onPlayingChanged: if (playing) last = playing
    readonly property var player: playing ?? (players.includes(last) ? last
                                : players.find(p => p.trackTitle !== "") ?? null)
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string line: MediaOptions.showArtist && artist !== "" ? title + " · " + artist : title

    Component { id: mediaMenu; MediaMenu { player: media.player } }

    color: playing ? Theme.dimmed : Theme.disabled
    visible: title !== ""
    icon: Icons.music
    text: line.length > 40 ? line.slice(0, 39) + "…" : line
    tooltip: [title, player?.trackArtist ?? ""].filter(t => t !== "").join("\n")
    active: menus.openItem === media
    onLeftClicked: menus.toggle(media, mediaMenu)
    onMiddleClicked: player?.togglePlaying()
    Connections { target: Menus; function onAsked(name) { media.menus.answer(name, "media", media, mediaMenu) } }
}
