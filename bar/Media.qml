import QtQuick
import Quickshell.Services.Mpris
import qs.common

// The track playing. While paused it stays, faded, until the app closes.
BarItem {
    id: media
    required property MenuHost menus
    property bool tight: false   // the bar is short of room: only a little of the title

    // playerctld only repeats what another player says.
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith("playerctld"))
    readonly property var playing: players.find(p => p.isPlaying) ?? null
    property var last: null
    onPlayingChanged: if (playing) last = playing
    readonly property var player: playing ?? (players.includes(last) ? last
                                : players.find(p => p.trackTitle !== "") ?? null)
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    // Both are cut on their own, so a long title does not push the artist out.
    function cut(text, n) { return text.length > n ? text.slice(0, n - 1) + "…" : text; }
    readonly property string line: tight ? cut(title, 14) : MediaOptions.showArtist && artist !== ""
                                   ? cut(title, 28) + " · " + cut(artist, 16) : cut(title, 32)

    Component { id: mediaMenu; MediaMenu { player: media.player } }

    color: playing ? dimmedInk : Qt.alpha(ink, Theme.disabled.a)
    visible: title !== ""
    icon: Icons.music
    text: line
    tooltip: [title, player?.trackArtist ?? ""].filter(t => t !== "").join("\n")
    active: menus.openItem === media
    onLeftPressed: menus.prepare(media, mediaMenu)
    onLeftClicked: menus.toggle(media, mediaMenu)
    onMiddleClicked: { if (player?.canTogglePlaying) Cove.tap(); player?.togglePlaying(); }
    Connections { target: Menus; function onAsked(name) { media.menus.answer(name, "media", media, mediaMenu) } }
}
