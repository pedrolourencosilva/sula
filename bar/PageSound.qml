import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Devices"
        SettingTiles {
            SettingTile { view: page.view; across: 2; text: "Output"; note: "Where sound plays"; icon: Icons.speaker; usable: false }
            SettingTile { view: page.view; across: 2; text: "Input"; note: "What hears you"; icon: Icons.volumeUp; usable: false }
        }
    }
    SettingSection {
        title: "Interface"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Interface sounds"
                note: "When something is clicked or changed"
                icon: Icons.volumeUp
                usable: Cove.allowed
                on: Cove.enabled
                // Heard both ways: the line plays before they go off, and again here once they are on.
                onToggled: value => {
                    Options.set("sounds", value);
                    if (value) Cove.toggle(true);
                }
            }
            SettingToggle { view: page.view; text: "Notification sound"; note: "When one arrives"; icon: Icons.bell; usable: false }
            SettingLevel { view: page.view; text: "Their volume"; icon: Icons.volumeDown; usable: false }
        }
    }
}
