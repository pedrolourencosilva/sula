import QtQuick
import qs.common

// The wallpaper, small, for the settings. The pictures there have one size, so they share one decode.
Image {
    id: picture
    source: WallpaperFile.path === "" ? "" : "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/")
    sourceSize.width: Theme.settingsWindowWidth * Screen.devicePixelRatio
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    readonly property real arrived: Math.max(0, Math.min(1, loaded.value))   // it takes a moment to read
    opacity: arrived
    scale: 1.04 - 0.04 * loaded.value   // settles into its place
    Spring { id: loaded; target: picture.status === Image.Ready ? 1 : 0 }
}
