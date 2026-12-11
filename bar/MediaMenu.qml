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
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    Component.onCompleted: readPosition()
    // Lyrics need fine steps; the progress bar alone does not.
    Timer {
        running: menu.player?.isPlaying ?? false
        repeat: true
        interval: Lyrics.shown && Lyrics.state === "ready" ? 33 : 500
        onTriggered: menu.readPosition()
    }
    Connections {
        target: menu.player
        function onPositionChanged() { menu.readPosition(); }
    }

    PlayerClock { id: heard; player: menu.player; active: Lyrics.shown && Lyrics.state === "ready" }

    // Wait for the whole description of a new track before asking for its lyrics.
    readonly property string track: (player?.trackArtist ?? "") + "\n" + (player?.trackTitle ?? "")
    readonly property bool wantsLyrics: Lyrics.shown
    onTrackChanged: { readPosition(); settle.restart(); }
    onWantsLyricsChanged: settle.restart()
    Timer {
        id: settle
        interval: 300
        running: true
        onTriggered: if (Lyrics.shown && menu.player)
            Lyrics.load(menu.player.trackArtist, menu.player.trackTitle, menu.player.trackAlbum, menu.length)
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
                color: Theme.highlight

                Icon { anchors.centerIn: parent; path: Icons.music; size: 26; color: Theme.dimmed }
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
                    color: Theme.dimmed
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        RowLayout {
            visible: menu.length > 0
            spacing: 10
            Layout.fillWidth: true

            Label {
                text: menu.clock(menu.dragging >= 0 ? menu.dragging : menu.position)
                color: Theme.dimmed
                Layout.preferredWidth: 34
            }
            Slider {
                Layout.fillWidth: true
                value: (menu.dragging >= 0 ? menu.dragging : menu.position) / Math.max(1, menu.length)
                onMoved: value => menu.dragging = value * menu.length
                onSettled: value => {
                    if (menu.player?.canSeek) {
                        menu.player.position = value * menu.length;
                        menu.position = value * menu.length;
                    }
                    menu.dragging = -1;
                }
            }
            Label {
                text: menu.clock(menu.length)
                color: Theme.dimmed
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 34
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
                    size: 30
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
                path: Icons.lyrics
                size: 19
                color: Lyrics.shown ? Theme.text : Theme.dimmed
                onClicked: Lyrics.shown = !Lyrics.shown
            }
        }

        // The layout jumps to the final size; the spring only moves what is drawn,
        // in step with the glass.
        Item {
            id: slot
            visible: Layout.preferredHeight > 0 || unfold.value > 0.5
            Layout.fillWidth: true
            Layout.preferredHeight: Lyrics.shown ? (lyricsView.item?.implicitHeight ?? 0) : 0
            Spring { id: unfold; target: slot.Layout.preferredHeight }

            Item {
                width: parent.width
                height: Math.max(0, unfold.value)
                clip: true
                Loader {
                    id: lyricsView
                    active: Lyrics.shown || unfold.value > 0.5
                    width: parent.width
                    sourceComponent: LyricsView { player: menu.player; position: menu.position + heard.error + Theme.lyricsLead }
                }
            }
        }
    }

    component IconButton: Item {
        id: button
        property string path: ""
        property int size: 24
        property color color: Theme.text
        signal clicked()

        implicitWidth: 36
        implicitHeight: 36

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.highlight
            opacity: hover.value
            Spring { id: hover; target: buttonMouse.containsMouse ? 1 : 0 }
        }
        Icon {
            anchors.centerIn: parent
            path: button.path
            size: button.size
            color: button.enabled ? button.color : Theme.disabled
        }
        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }
}
