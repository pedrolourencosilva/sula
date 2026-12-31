import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import qs.services

// What is playing, the controls, and the lyrics on request.
Item {
    id: menu
    property var player: null

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        pad: 14
        ends: {
            const song = controls.y + controls.height;
            return [song, song + (slot.visible ? column.spacing + Math.max(0, unfold.value) : 0)];
        }
    }

    implicitWidth: 340
    implicitHeight: column.implicitHeight + 28

    property real position: 0
    property real dragging: -1   // position being dragged to, -1 = not dragging
    readonly property real length: player?.lengthSupported ? player.length : 0

    function readPosition() { position = player?.position ?? 0; }
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        const two = n => String(n).padStart(2, "0");
        const hours = Math.floor(s / 3600), minutes = Math.floor(s / 60) % 60;
        return (hours > 0 ? hours + ":" + two(minutes) : minutes) + ":" + two(s % 60);
    }

    Component.onCompleted: { hasLyrics = hasLyrics; readPosition(); }   // from here on only what is heard changes it
    // Lyrics need fine steps; the progress bar alone does not.
    Timer {
        running: menu.player?.isPlaying ?? false
        repeat: true
        interval: menu.showingLyrics && Lyrics.state === "ready" ? 33 : 500
        onTriggered: menu.readPosition()
    }
    Connections {
        target: menu.player
        function onPositionChanged() { menu.readPosition(); }
    }

    PlayerClock { id: heard; player: menu.player; active: menu.showingLyrics && Lyrics.state === "ready" }

    // Wait for the whole description of a new track before asking for its lyrics.
    readonly property string track: (player?.trackArtist ?? "") + "\n" + (player?.trackTitle ?? "")
    // They are fetched with the menu open. The button comes when they are found, never while looking: most videos have none.
    // From one track to the next it stays as it was until the answer.
    property bool hasLyrics: Lyrics.state === "ready" && Lyrics.key === track
    function heardOfLyrics() {
        if (Lyrics.state === "ready" && Lyrics.lines.length > 0) hasLyrics = true;
        else if (Lyrics.state === "none" || Lyrics.state === "idle") hasLyrics = false;
    }
    Connections {
        target: Lyrics
        function onStateChanged() { menu.heardOfLyrics(); }
        function onLinesChanged() { menu.heardOfLyrics(); }   // from one track kept in memory to another the state is the same
    }
    readonly property bool showingLyrics: Lyrics.shown && hasLyrics
    onTrackChanged: { readPosition(); settle.restart(); }
    Timer {
        id: settle
        interval: 300
        running: true
        onTriggered: if (menu.player)
            Lyrics.load(menu.player.trackArtist, menu.player.trackTitle, menu.player.trackAlbum, menu.length)
    }

    // Two fingers sideways on the touchpad: next track, or back (to the start first, as players do).
    // One move per gesture: the touchpad keeps sending events for a while after the fingers stop.
    property real sideways: 0
    property bool moved: false
    Timer { id: gestureEnd; interval: 250; onTriggered: { menu.sideways = 0; menu.moved = false; } }
    WheelHandler {
        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
        onWheel: e => {
            if (Math.abs(e.angleDelta.x) <= Math.abs(e.angleDelta.y)) return;
            gestureEnd.restart();
            if (menu.moved) return;
            menu.sideways += e.angleDelta.x;
            if (Math.abs(menu.sideways) < 200) return;
            menu.moved = true;
            const p = menu.player;
            if (!p) return;
            if (menu.sideways < 0) { if (p.canGoNext) p.next(); }
            else if (menu.position > 3 && p.canSeek) { p.position = 0; menu.position = 0; }
            else if (p.canGoPrevious) p.previous();
        }
    }

    ColumnLayout {
        id: column
        x: 16; y: 14
        width: parent.width - 32
        spacing: 10

        RowLayout {
            spacing: 12
            Layout.fillWidth: true

            Cover {
                implicitWidth: 64
                implicitHeight: 64
                radius: 10
                address: menu.player?.trackArtUrl ?? ""
                symbolSize: Theme.largeIconSize
            }
            ColumnLayout {
                spacing: 3
                FadeText {
                    text: menu.player?.trackTitle ?? ""
                    font.weight: Theme.strongWeight
                    Layout.fillWidth: true
                }
                FadeText {
                    text: menu.player?.trackArtist ?? ""
                    visible: text !== ""
                    color: Theme.dimmed
                    Layout.fillWidth: true
                }
            }
        }

        RowLayout {
            id: times
            visible: menu.length > 0
            // Both as wide as the whole length, which the position never passes: the bar stays in the middle.
            readonly property real timeWidth: Math.max(34, Math.ceil(total.implicitWidth))
            spacing: 10
            Layout.fillWidth: true

            Label {
                text: menu.clock(menu.dragging >= 0 ? menu.dragging : menu.position)
                color: Theme.dimmed
                Layout.preferredWidth: times.timeWidth
            }
            Slider {
                Layout.fillWidth: true
                value: (menu.dragging >= 0 ? menu.dragging : Math.round(menu.position * 2) / 2) / Math.max(1, menu.length)   // the fine steps are for the lyrics
                onMoved: value => menu.dragging = value * menu.length
                onSettled: value => {
                    if (menu.player?.canSeek) {
                        Cove.level();
                        menu.player.position = value * menu.length;
                        menu.position = value * menu.length;
                    }
                    menu.dragging = -1;
                }
            }
            Label {
                id: total
                text: menu.clock(menu.length)
                color: Theme.dimmed
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: times.timeWidth
            }
        }

        Item {
            id: controls
            Layout.fillWidth: true
            implicitHeight: 36

            Row {
                anchors.centerIn: parent
                spacing: 12
                IconButton {
                    path: Icons.previous
                    enabled: menu.player?.canGoPrevious ?? false
                    onClicked: menu.player.previous()
                }
                IconButton {
                    path: menu.player?.isPlaying ? Icons.pause : Icons.play
                    size: Theme.extraLargeIconSize
                    enabled: menu.player?.canTogglePlaying ?? false
                    onClicked: menu.player.togglePlaying()
                }
                IconButton {
                    path: Icons.next
                    enabled: menu.player?.canGoNext ?? false
                    onClicked: menu.player.next()
                }
            }
            IconButton {
                anchors { right: parent.right; rightMargin: -8; verticalCenter: parent.verticalCenter }
                opacity: Math.max(0, Math.min(1, found.value))
                visible: opacity > 0.01
                Spring { id: found; target: menu.hasLyrics ? 1 : 0 }
                path: Icons.lyrics
                size: Theme.iconSize
                color: Lyrics.shown ? Theme.text : Theme.dimmed
                onClicked: if (menu.hasLyrics) Lyrics.shown = !Lyrics.shown
            }
        }

        // The layout jumps to the final size; the spring only moves what is drawn,
        // in step with the glass.
        Item {
            id: slot
            visible: Layout.preferredHeight > 0 || unfold.value > 0.5
            Layout.fillWidth: true
            Layout.preferredHeight: menu.showingLyrics ? (lyricsView.item?.implicitHeight ?? 0) + room : 0
            readonly property int room: sections.from(column.spacing) - column.spacing   // more, to be on a plate of their own
            MenuSpring { id: unfold; moves: true; target: slot.Layout.preferredHeight }

            Item {
                width: parent.width
                height: Math.max(0, unfold.value)
                clip: true
                Loader {
                    id: lyricsView
                    y: slot.room
                    active: menu.showingLyrics || unfold.value > 0.5
                    width: parent.width
                    sourceComponent: LyricsView { player: menu.player; position: menu.position + heard.error + Theme.lyricsLead }
                }
            }
        }
    }
}
