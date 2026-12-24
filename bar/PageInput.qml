import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    property var release: null   // the devices are followed while the page is up
    Component.onCompleted: release = InputDevices.acquire()
    Component.onDestruction: if (release) release()

    component Touch: SettingToggle {
        property string field
        view: page.view
        visible: TouchpadOptions.available(field)
        on: TouchpadOptions.value(field) === true
        onToggled: value => TouchpadOptions.set(field, value)
    }

    SettingSection {
        title: "Keyboard"
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Keyboard layouts"
                icon: Icons.globe
                visible: page.view.support.layouts
                content: CardLayouts { view: page.view }
            }
            SettingGroup {
                view: page.view
                text: "Keyboard shortcuts"
                visible: Shortcuts.identifiable
                icon: Icons.keyboard
                content: CardShortcuts { view: page.view }
            }
        }
    }
    SettingSection {
        title: "Mouse"
        visible: MouseOptions.available   // no mouse, no section
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Natural scrolling"
                key: "Mouse natural scrolling"
                note: "Roll the wheel away from you to move content up."
                icon: Icons.scrolling
                usable: MouseOptions.available
                on: MouseOptions.naturalScroll === true
                onToggled: value => MouseOptions.setNaturalScroll(value)
            }
        }
    }
    SettingSection {
        title: "Touchpad"
        visible: page.view.support.touchpad   // no touchpad, no section
        SettingRows {
            Touch { field: "naturalScroll"; text: "Natural scrolling"; note: "Content moves in the same direction as your fingers."; icon: Icons.scrolling }
            Touch { field: "tapToClick"; text: "Tap to click"; note: "Tap with one finger to click."; icon: Icons.tap }
            Touch { field: "disableWhileTyping"; text: "Disable touchpad while typing"; note: "Helps prevent accidental clicks and pointer movement."; icon: Icons.keyboard }
        }
    }
}
