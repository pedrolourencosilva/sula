import QtQuick
import QtQuick.Effects
import qs.common
import qs.options

// What is behind the desktop while it is edited: its wallpaper, soft and dark. The part of the screen from
// `from`, for the bar to go on with the same.
Item {
    id: backdrop
    required property var screen
    property point from
    clip: true

    // Blurred and darkened small, once, and kept as a picture: the effect alone put the blur together again at the size
    // of the screen on every frame, more than half of what editing cost (measured 2026-12-22, 4K: 3.2 ms, 1.8 of it this).
    Item {
        readonly property real times: backdrop.screen.width / width
        width: 320
        height: width * backdrop.screen.height / backdrop.screen.width
        x: -backdrop.from.x
        y: -backdrop.from.y
        scale: times
        transformOrigin: Item.TopLeft
        layer.enabled: true
        layer.smooth: true
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 24; autoPaddingEnabled: false }
            Image {
                anchors.fill: parent
                source: GlassPaper.address(WallpaperFile.pathFor(backdrop.screen.name))
                sourceSize.width: GlassPaper.width   // the one the glass has
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
            }
        }
        Rectangle { anchors.fill: parent; color: Qt.alpha("black", Theme.editShade) }
    }
}
