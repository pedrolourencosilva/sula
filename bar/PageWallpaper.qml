import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Picture"
        SettingRows {
            SettingLine {
                view: page.view
                text: "Change wallpaper"
                icon: Icons.image
                value: WallpaperFile.path.split("/").pop()
                chevron: true
                onChosen: { Cove.tap(); Wallpapers.toggle(); }
            }
        }
    }
    SettingSection {
        title: "Changing it"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Fade"
                note: "From one wallpaper to the next"
                icon: Icons.play
                on: WallpaperFile.transition !== "none"
                onToggled: value => WallpaperFile.setOption("transition", value ? "fade" : "none")
            }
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
