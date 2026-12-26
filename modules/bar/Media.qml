import QtQuick
import qs.common
import qs.modules.menus
import qs.common.options
import qs.services
import qs.common.state

// The track playing. While paused it stays, with the pause symbol, until the app closes.
BarItem {
    id: media
    required property MenuHost menus
    property bool tight: false   // the bar is short of room: only a little of the title

    readonly property var playing: Players.playing
    readonly property var player: Players.current
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    // Both are cut on their own, so a long title does not push the artist out.
    function cut(text, n) { return text.length > n ? text.slice(0, n - 1) + "…" : text; }
    readonly property string line: tight ? cut(title, 14) : MediaOptions.showArtist && artist !== ""
                                   ? cut(title, 28) + " · " + cut(artist, 16) : cut(title, 32)

    Component { id: mediaMenu; MediaMenu { player: media.player } }

    color: dimmedInk
    visible: title !== ""
    icon: playing ? Icons.music : Icons.pause
    iconTrim: 5   // both are narrow: else the empty part of the box adds to the space
    named: true
    limit: 130
    text: line
    readonly property bool whole: !upright && line === (artist !== "" ? title + " · " + artist : title)   // nothing cut, nothing left out
    tooltip: whole ? "" : [title, artist].filter(t => t !== "").join("\n")
    active: menus.openItem === media
    onLeftPressed: menus.prepare(media, mediaMenu)
    onLeftClicked: menus.toggle(media, mediaMenu)
    onMiddleClicked: { if (player?.canTogglePlaying) Cove.tap(); player?.togglePlaying(); }
    Connections {
        target: Menus
        function onAsked(name) { media.menus.answer(name, "media", media, mediaMenu); }
        function onSought(ask) { media.menus.offer(ask, "media", media, mediaMenu); }
    }
}
