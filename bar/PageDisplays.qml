import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    ScreenMap {}
    SettingSection {
        title: "Arrangement"
        SettingRows {
            SettingToggle { view: page.view; text: "Mirror the laptop"; note: "The same picture on both"; icon: Icons.devices; usable: false }
            SettingToggle { view: page.view; text: "Use this screen"; note: "Off, it stays dark"; icon: Icons.power; usable: false }
        }
    }
    SettingSection {
        title: "This screen"
        SettingRows {
            SettingLevel { view: page.view; text: "Brightness"; icon: Icons.brightness; usable: false }
            SettingLine { view: page.view; text: "Resolution"; icon: Icons.computer; unfolds: true; usable: false }
            SettingLine { view: page.view; text: "Refresh rate"; icon: Icons.speed; unfolds: true; usable: false }
            SettingPick { view: page.view; text: "Scale"; icon: Icons.search; options: ["100 %", "125 %", "150 %", "167 %", "200 %"]; usable: false }
        }
    }
    SettingSection {
        title: "Rotation"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            usable: false
            options: [{ value: "0", name: "0°", art: r0 }, { value: "1", name: "90°", art: r1 }, { value: "2", name: "180°", art: r2 }, { value: "3", name: "270°", art: r3 }]
            Component { id: r0; TurnedSketch {} }
            Component { id: r1; TurnedSketch { angle: 90 } }
            Component { id: r2; TurnedSketch { angle: 180 } }
            Component { id: r3; TurnedSketch { angle: 270 } }
            SettingFound { view: page.view; name: "Rotation" }
        }
    }
    SettingSection {
        title: "Night light"
        SettingRows {
            SettingPick { view: page.view; text: "Night light"; icon: Icons.sleep; options: ["Off", "At night", "Always"]; usable: false }
            SettingLevel { view: page.view; text: "Warmth"; icon: Icons.temperature; usable: false }
        }
    }
}
