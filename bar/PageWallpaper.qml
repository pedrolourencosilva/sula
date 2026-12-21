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
            text: "Wallpaper rotation"
            icon: Icons.coffee
            options: ["Never", "Hourly", "Daily"]
            value: WallpaperFile.rotation.charAt(0).toUpperCase() + WallpaperFile.rotation.slice(1)
            onPicked: name => WallpaperFile.setRotation(name.toLowerCase())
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
                    icon: Icons.play
                    on: WallpaperFile.transition !== "none"
                    onToggled: value => WallpaperFile.setOption("transition", value ? "fade" : "none")
                }
                SettingToggle {
                    view: page.view
                    visible: Quickshell.screens.length > 1
                    text: "Wallpaper per display"
                    icon: Icons.computer
                    on: WallpaperFile.perDisplay
                    onToggled: value => WallpaperFile.setPerDisplay(value)
                }
                SettingToggle {
                    view: page.view
                    visible: page.view.support.colors
                    text: "Wallpaper colours in apps"
                    note: "Use wallpaper colours in apps configured with Matugen."
                    icon: Icons.palette
                    on: WallpaperFile.colors
                    onToggled: value => WallpaperFile.setOption("colors", value)
                }
            }
        }
    }
}
