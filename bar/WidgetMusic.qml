import QtQuick
import Quickshell.Widgets
import qs.common

// The track on the desktop: its "cover" alone, or the "track" with its name and the controls, wide or large.
// No progress: every redraw down here has a cost. With no player, a dimmed symbol.
Item {
    id: music
    required property string version
    required property bool large
    required property bool covered
    property bool joined: false   // with others in a plate: the cover keeps a margin

    // Covered, it stays as it was
    property var track: ({ title: "", artist: "", art: "", playing: false, previous: false, toggle: false, next: false })
    readonly property var player: Players.current
    readonly property string found: covered ? "" : JSON.stringify({
        title: player?.trackTitle ?? "", artist: player?.trackArtist ?? "", art: player?.trackArtUrl ?? "",
        playing: player?.isPlaying ?? false,
        previous: player?.canGoPrevious ?? false, toggle: player?.canTogglePlaying ?? false, next: player?.canGoNext ?? false
    })
    onFoundChanged: read()
    Component.onCompleted: read()
    function read() { if (found !== "") track = JSON.parse(found); }
    readonly property bool any: track.title !== ""

    Loader {
        anchors.fill: parent
        sourceComponent: music.version === "cover" ? cover : !music.any ? none : music.large ? tall : wide
    }

    Component { id: none; Item { Icon { anchors.centerIn: parent; path: Icons.music; size: Theme.extraLargeIconSize; color: Theme.disabled } } }
    Component {
        id: cover
        Item {
            Spring { id: inset; target: music.joined ? 1 : 0 }
            Cover {
                anchors { fill: parent; margins: Theme.widgetGap * inset.value }
                radius: Theme.menuRadius + (Theme.tileRadius - Theme.menuRadius) * inset.value
                color: "transparent"
            }
        }
    }
    Component {
        id: wide
        Item {
            Cover { id: art; x: Theme.widgetGap; y: x; width: height; height: parent.height - 2 * y }
            Item {
                anchors { left: art.right; right: parent.right; top: art.top; bottom: art.bottom; leftMargin: Theme.widgetGap; rightMargin: Theme.widgetGap }
                Names { y: (controls.y - height) / 2; width: parent.width; lines: 2 }
                Controls { id: controls; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.widgetGap / 4 } }
            }
        }
    }
    Component {
        id: tall
        Item {
            Cover {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.widgetGap }
                width: height
                height: foot.y - 2 * Theme.widgetGap
            }
            Item {
                id: foot
                x: Theme.widgetGap
                y: parent.height - height - Theme.widgetGap
                width: parent.width - 2 * x
                height: names.height
                Names { id: names; width: parent.width - controls.width - Theme.widgetGap }
                Controls { id: controls; anchors { right: parent.right; rightMargin: -6; verticalCenter: parent.verticalCenter } }
            }
        }
    }

    component Names: Column {
        property int lines: 1
        spacing: Theme.widgetGap / 8
        Label {
            width: parent.width
            text: music.track.title
            font { pixelSize: Theme.largeFontSize; weight: Theme.strongWeight }
            wrapMode: Text.Wrap
            maximumLineCount: parent.lines
            elide: Text.ElideRight
        }
        Label {
            visible: text !== ""
            width: parent.width
            text: music.track.artist
            color: Theme.dimmed
            elide: Text.ElideRight
        }
    }
    component Controls: Row {
        spacing: 12   // as in the menu
        IconButton { path: Icons.previous; enabled: music.track.previous; onClicked: music.player?.previous() }
        IconButton {
            path: music.track.playing ? Icons.pause : Icons.play
            size: Theme.extraLargeIconSize
            enabled: music.track.toggle
            onClicked: music.player?.togglePlaying()
        }
        IconButton { path: Icons.next; enabled: music.track.next; onClicked: music.player?.next() }
    }

    component Picture: Image {
        property string address: ""
        anchors.fill: parent
        source: address
        sourceSize { width: Math.ceil(width * Screen.devicePixelRatio); height: Math.ceil(height * Screen.devicePixelRatio) }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    // The next cover comes in over the one before, once it has loaded.
    component Cover: ClippingRectangle {
        id: art
        readonly property string wanted: music.any ? music.track.art : ""
        property bool second: false   // which of the two is in front
        readonly property Picture front: second ? over : under
        readonly property Picture back: second ? under : over
        radius: Theme.tileRadius
        color: Theme.highlight
        onWantedChanged: load()
        Component.onCompleted: load()
        function load() { if (wanted !== "" && front.address !== wanted) back.address = wanted; turn(); }
        function turn() { if (wanted !== "" && back.address === wanted && back.status === Image.Ready) second = !second; }

        Icon { anchors.centerIn: parent; path: Icons.music; size: Theme.extraLargeIconSize; color: music.any ? Theme.dimmed : Theme.disabled }
        Item {
            anchors.fill: parent
            opacity: shown.value
            Spring {
                id: shown
                target: art.wanted !== "" && art.front.status === Image.Ready
                    && !(art.back.address === art.wanted && art.back.status === Image.Error) ? 1 : 0
            }
            Picture { id: under; onStatusChanged: art.turn() }
            Picture { id: over; onStatusChanged: art.turn(); opacity: crossing.value }
            Spring { id: crossing; target: art.second ? 1 : 0 }
        }
    }
}
