import QtQuick
import Quickshell.Hyprland
import qs.common
import qs.common.options

// The wallpaper of the desktop being edited.
Image {
    required property var screen
    width: screen?.width ?? 0
    height: screen?.height ?? 0
    source: screen ? GlassPaper.address(WallpaperFile.pathFor(screen.name)) : ""
    // Not `Screen`, which has the density only once its window is there: it read another size first
    readonly property real density: Hyprland.monitorFor(screen)?.scale ?? Screen.devicePixelRatio
    // As sharp as it ends: it is only larger while it comes and goes
    sourceSize: Qt.size(Math.ceil(width * Theme.editDesktop * density), Math.ceil(height * Theme.editDesktop * density))
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
}
