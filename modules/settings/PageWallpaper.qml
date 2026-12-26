import QtQuick
import Quickshell
import qs.common
import qs.common.options
import qs.services
import qs.common.state

SettingSection {
    id: page
    required property var view
    title: "Wallpaper"
    icon: Icons.image

    SettingRows {
        SettingLine {
            view: page.view
            text: "Change wallpaper"
            value: WallpaperFile.path.split("/").pop()
            leaves: true
            onChosen: Wallpapers.toggle()
        }
        SettingChoice {
            view: page.view
            text: "Change wallpaper automatically"
            options: ["Never", "Hourly", "Daily"]
            value: WallpaperFile.rotation.charAt(0).toUpperCase() + WallpaperFile.rotation.slice(1)
            onDecided: name => WallpaperFile.setRotation(name.toLowerCase())
        }
        SettingGroup {
            view: page.view
            text: "Wallpaper options"
            content: Column {
                SettingLine {
                    view: page.view
                    text: "Wallpaper folder"
                    leaves: true
                    visible: page.view.support.folder
                    value: WallpaperFile.effectiveFolder.replace(Quickshell.env("HOME"), "~")
                    note: WallpaperFile.folderError !== "" ? "Could not use this folder. Choose another one." : ""
                    usable: !FolderChooser.busy && !WallpaperFile.folderBusy
                    onChosen: {
                        Cove.tap();
                        FolderChooser.choose("Choose a wallpaper folder", WallpaperFile.effectiveFolder, path => WallpaperFile.setFolder(path));
                    }
                }
                SettingToggle {
                    view: page.view
                    text: "Fade between wallpapers"
                    on: WallpaperFile.transition !== "none"
                    onToggled: value => WallpaperFile.setOption("transition", value ? "fade" : "none")
                }
                SettingToggle {
                    view: page.view
                    visible: Quickshell.screens.length > 1
                    text: "Separate wallpaper for each display"
                    on: WallpaperFile.perDisplay
                    onToggled: value => WallpaperFile.setPerDisplay(value)
                }
            }
        }
    }
}
