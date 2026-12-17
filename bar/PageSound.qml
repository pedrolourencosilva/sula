import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Interface"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Interface sounds"
                note: "When something is clicked, opened or changed"
                icon: Icons.volumeUp
                enabled: Cove.allowed
                on: Cove.enabled
                // Heard both ways: `Cove.toggle` of the line plays before they go off, and again here once on.
                onToggled: value => {
                    Options.set("sounds", value);
                    if (value) Cove.toggle(true);
                }
            }
        }
    }
}
