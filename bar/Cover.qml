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
    onAddressChanged: load()
    Component.onCompleted: load()
    function load() { if (address !== "" && front.address !== address) back.address = address; turn(); }
    function turn() { if (address !== "" && back.address === address && back.status === Image.Ready) second = !second; }

    Icon { anchors.centerIn: parent; path: Icons.music; size: art.symbolSize; color: art.symbolColor }
    Item {
        anchors.fill: parent
        opacity: shown.value
        Spring {
            id: shown
            target: art.address !== "" && art.front.status === Image.Ready
                && !(art.back.address === art.address && art.back.status === Image.Error) ? 1 : 0
        }
        Picture { id: under; onStatusChanged: art.turn() }
        Picture { id: over; onStatusChanged: art.turn(); opacity: crossing.value }
        Spring { id: crossing; target: art.second ? 1 : 0 }
    }

    component Picture: Image {
        property string address: ""
        anchors.fill: parent
        source: address
        readonly property real density: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio   // that of `Screen` is rounded up
        sourceSize { width: Math.ceil(width * density); height: Math.ceil(height * density) }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
