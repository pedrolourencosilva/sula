import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.common

// What is playing, the controls, and the lyrics on request.
Item {
    id: menu
    property var player: null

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

    Component.onCompleted: readPosition()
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
    // They are fetched with the menu open, so the button can hide when there are none.
    readonly property bool hasLyrics: Lyrics.state === "loading" || Lyrics.state === "ready"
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

            ClippingRectangle {
                implicitWidth: 64
                implicitHeight: 64
                radius: 10
                color: Ink.of(this).highlight

                Icon { anchors.centerIn: parent; path: Icons.music; size: Theme.largeIconSize; color: Ink.of(this).dimmed }
                Image {
                    anchors.fill: parent
                    source: menu.player?.trackArtUrl ?? ""
                    sourceSize { width: 128; height: 128 }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: shown.value
                    Spring { id: shown; target: parent.status === Image.Ready ? 1 : 0 }
                }
            }
            ColumnLayout {
                spacing: 3
                Label {
                    text: menu.player?.trackTitle ?? ""
                    font.weight: Theme.strongWeight
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Label {
                    text: menu.player?.trackArtist ?? ""
                    visible: text !== ""
                    color: Ink.of(this).dimmed
                    elide: Text.ElideRight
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
                color: Ink.of(this).dimmed
                Layout.preferredWidth: times.timeWidth
            }
            Slider {
                Layout.fillWidth: true
                value: (menu.dragging >= 0 ? menu.dragging : menu.position) / Math.max(1, menu.length)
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
                color: Ink.of(this).dimmed
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: times.timeWidth
            }
        }

        Item {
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
                visible: menu.hasLyrics
                path: Icons.lyrics
                size: Theme.iconSize
                color: Lyrics.shown ? Ink.of(this).text : Ink.of(this).dimmed
                onClicked: Lyrics.shown = !Lyrics.shown
            }
        }

        // The layout jumps to the final size; the spring only moves what is drawn,
        // in step with the glass.
        Item {
            id: slot
            visible: Layout.preferredHeight > 0 || unfold.value > 0.5
            Layout.fillWidth: true
            Layout.preferredHeight: menu.showingLyrics ? (lyricsView.item?.implicitHeight ?? 0) : 0
            Spring { id: unfold; target: slot.Layout.preferredHeight }

            Item {
                width: parent.width
                height: Math.max(0, unfold.value)
                clip: true
                Loader {
                    id: lyricsView
                    active: menu.showingLyrics || unfold.value > 0.5
                    width: parent.width
                    sourceComponent: LyricsView { player: menu.player; position: menu.position + heard.error + Theme.lyricsLead }
                }
            }
        }
    }

    component IconButton: Item {
        id: button
        property string path: ""
        property int size: Theme.largeIconSize
        property color color: Ink.of(this).text
        signal clicked()

        implicitWidth: 36
        implicitHeight: 36

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Ink.of(this).highlight
            opacity: hover.value
            Spring { id: hover; target: buttonMouse.containsMouse ? 1 : 0 }
        }
        PressSpring { id: push; held: buttonMouse.pressed; contentSize: button.size; symbol: button.path }
        Icon {
            anchors.centerIn: parent
            scale: push.factor
            path: button.path
            size: button.size
            color: button.enabled ? button.color : Ink.of(this).disabled
        }
        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { Cove.tap(); button.clicked(); }
        }
    }
}
