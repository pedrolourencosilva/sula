import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Dock"
        AppBackground {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            switcher: false
            value: Options.dock
            onChosen: value => Options.set("dock", value)
            SettingFound { view: page.view; name: "Dock" }
        }
    }
    SettingSection {
        title: "Window switcher"
        AppBackground {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            switcher: true
            value: Options.switcher
            onChosen: value => Options.set("switcher", value)
            SettingFound { view: page.view; name: "Window switcher" }
        }
    }
    SettingSection {
        title: "Bar"
        SettingRows {   // goes into the menu of the music module, with the Edit bar
            SettingToggle {
                view: page.view
                text: "Artist in the bar"
                note: "After the name of the song"
                icon: Icons.music
                on: MediaOptions.showArtist
                onToggled: value => MediaOptions.set("showArtist", value)
            }
        }
    }
}
