import QtQuick
import qs.common

// The wallpaper for settings, cropped to fill this. It is the small one that GlassPaper keeps read, so with Liquid it
// is there from the first frame: read again, the samples faded in after the page had opened. Cropped here and not by
// the Image, as for Qt a picture with PreserveAspectCrop is another one, and it reads the file again.
Item {
    id: picture
    clip: true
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
    Spring { id: loaded; target: paper.status === Image.Ready ? 1 : 0 }
}
