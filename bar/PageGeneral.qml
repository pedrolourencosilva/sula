import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Apps"
        SettingTiles {
            SettingTile { view: page.view; across: 4; text: "Default apps"; note: "Browser, files, terminal"; icon: Icons.apps; usable: false }
            SettingTile { view: page.view; across: 4; text: "Start with the session"; note: "Apps opened at login"; icon: Icons.play; usable: false }
            SettingTile { view: page.view; across: 4; text: "Language and region"; note: "Words, dates, numbers"; icon: Icons.globe; usable: false }
            SettingTile { view: page.view; across: 4; text: "About"; note: "Kyma"; icon: Icons.computer; usable: false }
        }
    }
    SettingSection {
        title: "Open settings as"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [{ value: "side", name: "Menu", art: menu }, { value: "window", name: "Window", art: window_ }]
            value: Options.settings
            onChosen: value => Options.set("settings", value)
            Component { id: menu; ScreenSketch { shows: "menu" } }
            Component { id: window_; ScreenSketch { shows: "window" } }
            SettingFound { view: page.view; name: "Open settings as" }
        }
        SettingRows {
            SettingToggle { view: page.view; text: "Update notices"; note: "A mark in the bar when there are any"; icon: Icons.bolt; usable: false }
        }
    }
    SettingSection {
        title: "Data"
        SettingTiles {
            SettingTile { view: page.view; across: 3; text: "Calendars"; note: "Your events"; icon: Icons.calculate; usable: false }
            SettingTile { view: page.view; across: 3; text: "Screenshots folder"; note: "Where captures go"; icon: Icons.folder; usable: false }
            SettingTile { view: page.view; across: 3; text: "Clear the clipboard"; note: "All that was copied"; icon: Icons.clear; usable: false }
        }
        SettingRows {
            SettingToggle { view: page.view; text: "Keep clipboard history"; note: "What you copy stays until you clear it"; icon: Icons.file; usable: false }
        }
    }
}
