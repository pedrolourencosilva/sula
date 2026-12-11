import QtQuick
import Quickshell
import Quickshell.Io

// How far Quickshell's idea of a player's position is from the player's own. Quickshell asks
// once and counts by itself, but some players only say a new position every second: asked at
// the wrong moment, it stays up to a second late. So this waits for the position to change.
Scope {
    id: clock
    property var player: null
    property bool active: false
    property real error: 0   // to add to player.position, in seconds

    readonly property bool running: active && (player?.isPlaying ?? false)
    onRunningChanged: again()
    onPlayerChanged: again()
    Connections {
        target: clock.player
        function onPositionChanged() { clock.again(); }   // Quickshell asked again, or a seek
        function onPostTrackChanged() { clock.again(); }
    }
    function again() {
        error = 0;
        ask.running = false;
        if (running) soon.restart(); else soon.stop();
    }

    Timer { id: soon; interval: 300; onTriggered: if (clock.running) ask.running = true }
    Timer { running: clock.running; repeat: true; interval: 10000; onTriggered: ask.running = true }   // a player may stall

    Process {
        id: ask
        // Prints the first position that is not the one before: just said, so not old.
        command: ["sh", "-c", `
            old=; i=0
            while [ $i -lt 40 ]; do
                now=$(busctl --user get-property "$0" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player Position) || exit
                [ -n "$old" ] && [ "$now" != "$old" ] && { echo "$now"; exit; }
                old=$now; i=$((i + 1)); sleep 0.05
            done`, clock.player?.dbusName ?? ""]
        stdout: SplitParser {
            onRead: text => {
                const said = Number(text.split(" ")[1]) / 1e6;   // "x 12345678"
                if (clock.running && said >= 0) clock.error = said - clock.player.position;
            }
        }
    }
}
