import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Picture"
        SettingTiles {
            SettingTile {
                view: page.view
                across: 2
                text: "Change wallpaper"
                note: WallpaperFile.path.split("/").pop()
                icon: Icons.image
                onChosen: Wallpapers.toggle()
            }
            SettingTile { view: page.view; across: 2; text: "Folder"; note: "Where the pictures are"; icon: Icons.folder; usable: false }
        }
    }
    SettingSection {
        title: "Changing it"
        SettingRows {
            SettingPick { view: page.view; text: "Change by itself"; icon: Icons.coffee; options: ["Never", "Hourly", "Daily"]; usable: false }
            SettingToggle {
                view: page.view
                text: "Fade"
                note: "From one wallpaper to the next"
                icon: Icons.play
                on: WallpaperFile.transition !== "none"
                onToggled: value => WallpaperFile.setOption("transition", value ? "fade" : "none")
            }
            SettingToggle { view: page.view; text: "One per screen"; note: "Each monitor its own"; icon: Icons.computer; usable: false }
            SettingToggle {
                view: page.view
                visible: page.view.followsColors
                text: "Colours in the apps"
                note: "They follow the wallpaper"
                icon: Icons.palette
                on: WallpaperFile.colors
                onToggled: value => WallpaperFile.setOption("colors", value)
            }
        }
    }
}
