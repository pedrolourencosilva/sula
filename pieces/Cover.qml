import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.common

// The cover of a track, on the desktop and in the menu. The next one comes in over the one before, once it has loaded.
ClippingRectangle {
    id: art
    property string address: ""
    property int symbolSize: Theme.extraLargeIconSize
    property color symbolColor: Theme.dimmed
    property bool second: false   // which of the two is in front
    readonly property Picture front: second ? over : under
    readonly property Picture back: second ? under : over
    radius: Theme.tileRadius
    color: Theme.highlight
    // Each size is one more download: while it changes, the picture there is stretches
    readonly property real density: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio   // that of `Screen` is rounded up
    readonly property size due: Qt.size(Math.ceil(width * density), Math.ceil(height * density))
    property size drawn
    onDueChanged: settling.restart()
    Timer { id: settling; interval: 150; onTriggered: art.drawn = art.due }
    onAddressChanged: load()
    Component.onCompleted: { drawn = due; load(); }
    function load() { if (address !== "" && front.address !== address) back.address = address; turn(); }
    function turn() { if (address !== "" && back.address === address && back.status === Image.Ready) second = !second; }

    Icon { anchors.centerIn: parent; path: Icons.music; size: art.symbolSize; color: art.symbolColor }
    Item {
        anchors.fill: parent
        opacity: shown.value
        Spring {
            id: shown
            target: art.address !== "" && art.front.had
                && !(art.back.address === art.address && art.back.failed) ? 1 : 0
        }
        Picture { id: under }
        Picture { id: over; opacity: crossing.value }
        Spring { id: crossing; target: art.second ? 1 : 0 }
    }

    component Picture: Image {
        id: picture
        property string address: ""
        property bool had: false      // it has come, at this size or another
        property bool failed: false   // and not come since
        property int tries: 0
        property bool renewing: false
        anchors.fill: parent
        source: renewing ? "" : address
        sourceSize: art.drawn
        retainWhileLoading: true
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onAddressChanged: { had = false; failed = false; tries = 0; retry.stop(); }
        onStatusChanged: {
            if (status === Image.Ready) { had = true; failed = false; tries = 0; }
            else if (status === Image.Error) { had = false; failed = true; if (tries < 5 && address.startsWith("http")) retry.start(); }
            art.turn();
        }
        Timer {   // the connection may have closed: after 1, 2, 4, 8 and 16 s
            id: retry
            interval: 1000 * 2 ** picture.tries
            onTriggered: { picture.tries++; picture.renewing = true; picture.renewing = false; }
        }
    }
}
