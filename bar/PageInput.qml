import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Keyboard"
        SettingTiles {
            SettingTile { view: page.view; across: 2; text: "Layouts"; note: "What you type on"; icon: Icons.keyboard; usable: false }
            SettingTile { view: page.view; across: 2; text: "Shortcuts"; note: "Read and change"; icon: Icons.search; usable: false }
        }
        SettingRows {
            SettingPick { view: page.view; text: "Key repeat"; icon: Icons.speed; options: ["Slow", "Default", "Fast"]; usable: false }
        }
    }
    SettingSection {
        title: "Mouse"
        SettingRows {
            SettingLevel { view: page.view; text: "Speed"; icon: Icons.mouse; usable: false }
            SettingPick { view: page.view; text: "Primary button"; icon: Icons.mouse; options: ["Left", "Right"]; usable: false }
            SettingToggle { view: page.view; text: "Flat acceleration"; note: "The same at any speed"; icon: Icons.speed; usable: false }
            SettingToggle { view: page.view; text: "Scroll with the content"; note: "Like a touchpad"; icon: Icons.play; usable: false }
        }
    }
    SettingSection {
        title: "Touchpad"
        SettingRows {
            SettingToggle { view: page.view; text: "Natural scrolling"; note: "The content follows the fingers"; icon: Icons.play; usable: false }
            SettingToggle { view: page.view; text: "Tap to click"; note: "A tap is a click"; icon: Icons.check; usable: false }
            SettingToggle { view: page.view; text: "Off while typing"; note: "No stray touches"; icon: Icons.keyboard; usable: false }
            SettingLine { view: page.view; text: "Gestures"; icon: Icons.more; unfolds: true; usable: false }
        }
    }
}
