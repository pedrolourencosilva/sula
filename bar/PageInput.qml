import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    property var release: null   // the devices are followed while the page is up
    Component.onCompleted: release = InputDevices.acquire()
    Component.onDestruction: if (release) release()

    function unfold(name) { view.opened = view.opened === name ? "" : name; }
    component Card: SettingUnfold {   // under a row of blocks
        property string name
        view: page.view
        out: page.view.opened === name
        width: parent?.width ?? 0
        lead: Theme.settingsTileGap
    }
    component Block: SettingTile {
        view: page.view
        open: page.view.opened === text
        onChosen: page.unfold(text)
    }
    component Touch: SettingToggle {
        property string field
        view: page.view
        usable: TouchpadOptions.available(field)
        on: TouchpadOptions.value(field) === true
        onToggled: value => TouchpadOptions.set(field, value)
    }

    SettingSection {
        title: "Keyboard"
        Column {
            width: parent.width
            SettingTiles {
                Block { across: 2; text: "Layouts"; note: "What you type on"; icon: Icons.keyboard; usable: KeyboardOptions.available }
                Block { across: 2; text: "Shortcuts"; note: "Read and change"; icon: Icons.search }
            }
            Card { name: "Layouts"; content: CardLayouts { view: page.view } }
            Card { name: "Shortcuts"; content: CardShortcuts { view: page.view } }
        }
        SettingRows {
            SettingPick {
                readonly property var ids: ["slow", "default", "fast"]
                view: page.view
                text: "Key repeat"
                icon: Icons.speed
                options: ["Slow", "Default", "Fast"]
                usable: KeyboardOptions.repeatReady
                value: options[ids.indexOf(KeyboardOptions.repeatPreset)] ?? ""
                onPicked: name => KeyboardOptions.setRepeatPreset(ids[options.indexOf(name)])
            }
        }
    }
    SettingSection {
        title: "Mouse"
        visible: !MouseOptions.ready || MouseOptions.available   // no mouse, no section
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Scroll with the content"
                note: "Like a touchpad"
                icon: Icons.play
                usable: MouseOptions.available
                on: MouseOptions.naturalScroll === true
                onToggled: value => MouseOptions.setNaturalScroll(value)
            }
        }
    }
    SettingSection {
        title: "Touchpad"
        visible: !TouchpadOptions.ready || TouchpadOptions.hasTouchpad   // no touchpad, no section
        SettingRows {
            Touch { field: "naturalScroll"; text: "Natural scrolling"; note: "The content follows the fingers"; icon: Icons.play }
            Touch { field: "tapToClick"; text: "Tap to click"; note: "A tap is a click"; icon: Icons.check }
            Touch { field: "disableWhileTyping"; text: "Off while typing"; note: "No stray touches"; icon: Icons.keyboard }
        }
    }
}
