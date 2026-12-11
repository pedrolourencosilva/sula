import QtQuick
import qs.common

// The lyrics, following the music. Scroll to look around, click a line to go there.
Item {
    id: view
    required property var player
    property real position: 0   // of the music, in seconds

    readonly property bool ready: Lyrics.state === "ready"
    implicitHeight: ready ? Theme.lyricsHeight : 36

    readonly property int current: {
        const lines = Lyrics.lines;
        let found = -1;
        for (let i = 0; i < lines.length && lines[i].start <= position; i++) found = i;
        return found;
    }

    property bool browsing: false   // scrolled by hand
    property real browseY: 0
    Timer { id: backToMusic; interval: 4000; onTriggered: view.browsing = false }

    // Where the column must be for the current line to sit a bit above the middle.
    readonly property real followY: {
        column.height;   // recompute when the lines get their final size
        const line = repeater.count > 0 ? repeater.itemAt(Math.max(0, current)) : null;
        // Never below the top, so the start leaves no gap above.
        return line ? Math.min(0, Theme.lyricsHeight * 0.4 - line.y - line.height / 2) : 0;
    }

    Spring { id: scroll; target: view.browsing ? view.browseY : view.followY }
    Connections {
        target: Lyrics
        function onLinesChanged() { view.browsing = false; Qt.callLater(scroll.snap); }
    }

    Label {
        visible: !view.ready
        anchors.centerIn: parent
        color: Theme.dimmed
        text: Lyrics.state === "loading" ? "Looking for lyrics…" : "No lyrics"
    }

    Item {
        anchors.fill: parent
        visible: view.ready
        clip: true

        Column {
            id: column
            width: parent.width
            y: scroll.value
            spacing: 10

            Repeater {
                id: repeater
                model: view.ready ? Lyrics.lines : []

                Label {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property bool active: index === view.current

                    // Lines fade near the top and bottom edges.
                    readonly property real edge: Math.min(y + column.y + height, Theme.lyricsHeight - y - column.y)

                    width: column.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.lyricsSize
                    font.weight: Theme.strongWeight
                    opacity: Math.max(0, Math.min(1, edge / 28))
                    transformOrigin: Item.Left
                    scale: 0.94 + 0.06 * highlight.value

                    // With word times, the active line lights up word by word.
                    readonly property bool byWord: active && modelData.words.length > 0
                    textFormat: byWord ? Text.StyledText : Text.PlainText
                    text: byWord ? view.sung(modelData.words) : (modelData.text || "♪")
                    color: byWord ? Theme.text
                         : view.mix(Theme.disabled, Theme.text, highlight.value)

                    Spring { id: highlight; target: line.active ? 1 : 0 }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (!view.player?.canSeek) return;
                            view.player.position = line.modelData.start;
                            view.browsing = false;
                        }
                    }
                }
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                const from = view.browsing ? view.browseY : view.followY;
                view.browseY = Math.max(Theme.lyricsHeight * 0.4 - column.height,
                    Math.min(0, from + e.angleDelta.y * 0.6));
                view.browsing = true;
                backToMusic.restart();
            }
        }
    }

    function mix(a, b, t) {
        const k = Math.max(0, Math.min(1, t));
        return Qt.rgba(1, 1, 1, a.a + (b.a - a.a) * k);
    }

    function sung(words) {
        return words.map(w => {
            const light = mix(Theme.disabled, Theme.text, (position - w.start) / 0.25);
            const safe = w.text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            return '<font color="' + light + '">' + safe + '</font>';
        }).join("");
    }
}
