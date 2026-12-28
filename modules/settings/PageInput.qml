import QtQuick
import qs.common
import qs.common.options
import qs.services

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property bool settled: InputDevices.ready && InputDevices.hardwareReady || InputDevices.error !== ""   // until then it waits, unseen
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
        icon: Icons.keyboard
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Keyboard shortcuts"
                visible: Shortcuts.readable
                content: CardShortcuts { view: page.view }
            }
            SettingGroup {
                view: page.view
                text: "Keyboard layouts"
                visible: page.view.support.layouts
                content: CardLayouts { view: page.view }
            }
        }
    }
    SettingSection {
        title: "Mouse"
        icon: Icons.mouse
        visible: MouseOptions.available   // no mouse, no section
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Natural scrolling"
                key: "Mouse natural scrolling"
                note: "Roll the wheel forwards to move content up."
                usable: MouseOptions.available
                on: MouseOptions.naturalScroll === true
                onToggled: value => MouseOptions.setNaturalScroll(value)
            }
        }
    }
    SettingSection {
        title: "Touchpad"
        icon: Icons.tap
        visible: page.view.support.touchpad   // no touchpad, no section
        SettingRows {
            Touch { field: "naturalScroll"; text: "Natural scrolling"; note: "Content follows your fingers." }
            Touch { field: "tapToClick"; text: "Tap to click" }
            Touch { field: "disableWhileTyping"; text: "Disable touchpad while typing" }
        }
    }
}
