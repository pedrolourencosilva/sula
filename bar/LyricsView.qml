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

    property bool browsing: false   // scrolled by hand, until the button or a click brings it back
    property real browseY: 0
    readonly property bool away: browsing && Math.abs(browseY - followY) > 24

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

    // The note and the lines trade places with one spring, so they move together.
    Spring { id: shown; target: view.ready ? 1 : 0 }

    Label {
        visible: shown.value < 0.99
        opacity: 1 - shown.value
        anchors.centerIn: parent
        color: Ink.of(this).dimmed
        text: Lyrics.state === "loading" ? "Looking for lyrics…" : "No lyrics"
    }

    Item {
        anchors.fill: parent
        visible: shown.value > 0.01
        opacity: shown.value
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
                    font.pixelSize: Theme.largeFontSize
                    font.weight: Theme.strongWeight
                    opacity: Math.max(0, Math.min(1, edge / 28))
                    transformOrigin: Item.Left
                    scale: 0.94 + 0.06 * highlight.value
                    readonly property bool hovered: lineMouse.containsMouse && (view.player?.canSeek ?? false)

                    // With word times, the active line lights up word by word.
                    readonly property bool byWord: active && modelData.words.length > 0
                    textFormat: byWord ? Text.StyledText : Text.PlainText
                    text: byWord ? view.sung(modelData.words) : (modelData.text || "♪")
                    color: byWord ? Ink.of(this).text
                         : view.mix(view.mix(Ink.of(this).disabled, Ink.of(this).dimmed, hover.value), Ink.of(this).text, highlight.value)

                    Spring { id: highlight; target: line.active ? 1 : 0 }
                    Spring { id: hover; target: line.hovered ? 1 : 0 }

                    MouseArea {
                        id: lineMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (!view.player?.canSeek) return;
                            Cove.tap();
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
                if (Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y)) return;   // sideways skips tracks
                const from = view.browsing ? view.browseY : view.followY;
                view.browseY = Math.max(Theme.lyricsHeight * 0.4 - column.height,
                    Math.min(0, from + e.angleDelta.y * 0.6));
                view.browsing = true;
            }
        }
    }

    // Back to the line that is playing, once the lyrics have been scrolled away from it.
    Rectangle {
        id: recentre
        property bool paper: false   // its own glass stays dark
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
        visible: pill.value > 0.01
        opacity: pill.value
        scale: 0.9 + 0.1 * pill.value
        width: pillText.implicitWidth + 24
        height: 28
        radius: height / 2
        color: BarTone.popup
        border { width: 1; color: Ink.of(this).hairline }
        Spring { id: pill; target: view.ready && view.away ? 1 : 0 }

        Label { id: pillText; anchors.centerIn: parent; text: "Current line"; font.weight: Theme.strongWeight }
        MouseArea { anchors.fill: parent; onClicked: { Cove.tap(); view.browsing = false; } }
    }

    function mix(a, b, t) {
        const k = Math.max(0, Math.min(1, t));
        return Qt.alpha(b, a.a + (b.a - a.a) * k);
    }

    function sung(words) {
        const ink = Ink.of(view);
        return words.map(w => {
            const light = mix(ink.disabled, ink.text, (position - w.start) / 0.25);
            const safe = w.text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            return '<font color="' + light + '">' + safe + '</font>';
        }).join("");
    }
}
