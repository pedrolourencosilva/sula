import QtQuick
import qs.common

// The wallpaper of the desktop being edited. Its menu has one too, unseen: Qt keeps it read, and Edit starts sooner.
Image {
    required property var screen
    width: screen?.width ?? 0
    height: screen?.height ?? 0
    source: screen ? GlassPaper.address(WallpaperFile.pathFor(screen.name)) : ""
    // As sharp as it ends: it is only larger while it comes and goes
    sourceSize: Qt.size(Math.ceil(width * Theme.editDesktop * Screen.devicePixelRatio), Math.ceil(height * Theme.editDesktop * Screen.devicePixelRatio))
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
}
