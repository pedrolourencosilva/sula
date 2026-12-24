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
            SettingChoice {
                readonly property var ids: ["slow", "default", "fast"]
                view: page.view
                text: "Key repeat"
                icon: Icons.speed
                options: ["Slow", "Default", "Fast"]
                usable: KeyboardOptions.repeatReady
                value: options[ids.indexOf(KeyboardOptions.repeatPreset)] ?? ""
                onDecided: name => KeyboardOptions.setRepeatPreset(ids[options.indexOf(name)])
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
                note: "Content moves the same way as the wheel, as on a touchscreen."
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
            Touch { field: "naturalScroll"; text: "Natural scrolling"; note: "Content follows your fingers, as on a touchscreen."; icon: Icons.scrolling }
            Touch { field: "tapToClick"; text: "Tap to click"; icon: Icons.tap }
            Touch { field: "disableWhileTyping"; text: "Disable while typing"; note: "Prevents accidental clicks from your palms."; icon: Icons.keyboard }
        }
    }
}
