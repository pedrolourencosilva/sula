import Quickshell
import Quickshell.Services.Mpris
import qs.common

// Only shown while something is playing.
BarItem {
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? null
    readonly property string title: player?.trackTitle ?? ""

    color: Theme.dimmed
    text: title === "" ? "" : "􀑪  " + (title.length > 32 ? title.slice(0, 31) + "…" : title)
    tooltip: [title, player?.trackArtist ?? ""].filter(t => t !== "").join("\n")
    onLeftClicked: Quickshell.execDetached(["serpantinum", "msg", "toggle", "music"])
    onMiddleClicked: player?.togglePlaying()
}
