import QtQuick
import qs.common

// The wallpaper, small, for the settings. The pictures there have one size, so they share one decode.
Image {
    id: picture
    source: WallpaperFile.path === "" ? "" : "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/")
    sourceSize.width: Theme.settingsWindowWidth * Screen.devicePixelRatio
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    opacity: Math.max(0, Math.min(1, loaded.value))
    Spring { id: loaded; target: picture.status === Image.Ready ? 1 : 0 }
}
