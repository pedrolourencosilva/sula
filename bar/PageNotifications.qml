import QtQuick
import Quickshell
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Where they come out"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            usable: false
            options: [{ value: "l", name: "Left", art: atLeft }, { value: "c", name: "Centre", art: atCentre }, { value: "r", name: "Right", art: atRight }]
            value: "r"   // where they come out now
            Component { id: atLeft; ScreenSketch { at: 0 } }
            Component { id: atCentre; ScreenSketch { at: 0.5 } }
            Component { id: atRight; ScreenSketch { at: 1 } }
            SettingFound { view: page.view; name: "Where they come out" }
        }
    }
    SettingSection {
        title: "Showing"
        SettingRows {
            SettingPick { view: page.view; text: "On"; icon: Icons.computer; options: ["The screen in use"].concat(Quickshell.screens.map(s => s.name.startsWith("eDP") ? "Laptop" : s.model)); value: "The screen in use"; usable: false }
            SettingPick { view: page.view; text: "Stay for"; icon: Icons.coffee; options: ["3 s", "5 s", "10 s"]; usable: false }
            SettingToggle { view: page.view; text: "Hide the text"; note: "Only the app's name shows"; icon: Icons.eyeOff; usable: false }
        }
    }
    SettingSection {
        title: "Quiet"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Do not disturb"
                note: "Only critical ones show"
                icon: Icons.bellOff
                on: Notices.quiet
                onToggled: value => Notices.setQuiet(value)
            }
            SettingToggle { view: page.view; text: "While sharing the screen"; note: "Keeps them to the bell"; icon: Icons.computer; usable: false }
            SettingLine { view: page.view; text: "By app"; icon: Icons.apps; unfolds: true; usable: false }
        }
    }
}
