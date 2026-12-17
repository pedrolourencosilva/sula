import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Item {   // the one thing here that opens something of its own: the white of "Done"
        width: parent.width
        height: Theme.settingsAction
        Rectangle {
            anchors.centerIn: parent
            width: caption.width + 56
            height: parent.height
            radius: height / 2
            color: Theme.text
            scale: 1 - (1 - Theme.pressScale) * 0.4 * press.value
            PressSpring { id: press; held: over.pressed }
            MouseArea {
                id: over
                anchors.fill: parent
                onPressed: Arrange.aim()
                onReleased: if (!containsMouse) Arrange.unaim()
                onCanceled: Arrange.unaim()
                onClicked: { Cove.tap(); Arrange.ask(page.Screen.name); }
            }
            Row {
                id: caption
                anchors.centerIn: parent
                spacing: 8
                Icon { anchors.verticalCenter: parent.verticalCenter; size: Theme.smallIconSize; path: Icons.tune; color: Theme.dark }
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Edit bar"; font.weight: Theme.strongWeight; color: Theme.dark }
            }
        }
        SettingFound { view: page.view; name: "Edit bar" }
    }
    SettingSection {
        title: "Dock"
        AppBackground {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            switcher: false
            value: Options.dock
            onChosen: value => Options.set("dock", value)
            SettingFound { view: page.view; name: "Dock background" }
        }
        SettingRows {
            SettingToggle { view: page.view; text: "Open on a free screen"; note: "Off, only under the pointer"; icon: Icons.eye; usable: false }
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
            SettingFound { view: page.view; name: "Switcher background" }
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
