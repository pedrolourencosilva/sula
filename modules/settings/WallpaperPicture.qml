import QtQuick
import Quickshell
import qs.common
import qs.common.state

// The wallpaper for settings, cropped to fill this. It is the small one that GlassPaper keeps read, so with Liquid it
// is there from the first frame: read again, the samples faded in after the page had opened. Cropped here and not by
// the Image, as for Qt a picture with PreserveAspectCrop is another one, and it reads the file again.
// Drawn larger than that one is, as in the settings in full screen, a finer one comes over it.
Item {
    id: picture
    clip: true
    property bool blurred: false   // then the small one is enough
    readonly property bool fine: !blurred && width * Settings.zoom * (QsWindow.window?.devicePixelRatio ?? 1) > 1.1 * GlassPaper.width
    readonly property real arrived: Math.max(0, Math.min(1, loaded.value))   // it takes a moment to read when nothing keeps it
    opacity: arrived
    scale: 1.04 - 0.04 * loaded.value   // settles into its place
    Image {
        id: paper
        readonly property real fit: Math.max(picture.width / Math.max(1, implicitWidth), picture.height / Math.max(1, implicitHeight))
        anchors.centerIn: parent
        width: implicitWidth * fit
        height: implicitHeight * fit
        source: GlassPaper.source
        sourceSize.width: GlassPaper.width
        asynchronous: true
        mipmap: true   // drawn much smaller than it is
    }
    Loader {
        anchors.fill: paper
        active: picture.fine
        sourceComponent: Image {
            source: GlassPaper.source
            sourceSize.width: GlassPaper.fineWidth
            asynchronous: true
            mipmap: true
        }
    }
    Spring { id: loaded; target: paper.status === Image.Ready ? 1 : 0 }
}
