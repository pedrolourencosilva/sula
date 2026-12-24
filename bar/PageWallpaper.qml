import QtQuick
import Quickshell
import qs.common

SettingSection {
    id: page
    required property var view
    title: "Wallpaper"

    SettingRows {
        SettingLine {
            view: page.view
            text: "Change wallpaper"
            value: WallpaperFile.path.split("/").pop()
            icon: Icons.image
            chevron: true
            onChosen: Wallpapers.toggle()
        }
        SettingChoice {
            view: page.view
            text: "Change automatically"
            icon: Icons.renew
            options: ["Never", "Hourly", "Daily"]
            value: WallpaperFile.rotation.charAt(0).toUpperCase() + WallpaperFile.rotation.slice(1)
            onDecided: name => WallpaperFile.setRotation(name.toLowerCase())
        }
        SettingGroup {
            view: page.view
            text: "Wallpaper options"
            icon: Icons.tune
            content: SettingRows {
                SettingLine {
                    view: page.view
                    text: "Wallpaper folder"
                    visible: page.view.support.folder
                    value: WallpaperFile.effectiveFolder.replace(Quickshell.env("HOME"), "~")
                    note: WallpaperFile.folderError !== "" ? "Could not use that folder." : ""
                    icon: Icons.folder
                    usable: !FolderChooser.busy && !WallpaperFile.folderBusy
                    onChosen: {
                        Cove.tap();
                        FolderChooser.choose("Choose a wallpaper folder", WallpaperFile.effectiveFolder, path => WallpaperFile.setFolder(path));
                    }
                }
                SettingToggle {
                    view: page.view
                    text: "Fade between wallpapers"
                    icon: Icons.motion
                    on: WallpaperFile.transition !== "none"
                    onToggled: value => WallpaperFile.setOption("transition", value ? "fade" : "none")
                }
                SettingToggle {
                    view: page.view
                    visible: Quickshell.screens.length > 1
                    text: "Different wallpaper per display"
                    icon: Icons.computer
                    on: WallpaperFile.perDisplay
                    onToggled: value => WallpaperFile.setPerDisplay(value)
                }
                SettingToggle {
                    view: page.view
                    visible: page.view.support.colors
                    text: "Wallpaper colours in apps"
                    note: "For the apps you have set up in Matugen."
                    icon: Icons.palette
                    on: WallpaperFile.colors
                    onToggled: value => WallpaperFile.setOption("colors", value)
                }
            }
        }
    }
}
