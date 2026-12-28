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

    SettingSection {   // open and first: under a line to unfold nobody found them
        id: shortcuts
        readonly property bool found: page.view.found === "Keyboard shortcuts"
        onFoundChanged: if (found) page.view.reveal(shortcuts)
        Component.onCompleted: if (found) page.view.reveal(shortcuts)
        title: "Keyboard shortcuts"
        icon: Icons.keyboard
        visible: Shortcuts.readable
        note: list.note
        CardShortcuts { id: list; view: page.view }
    }
    SettingSection {
        title: "Keyboard"
        icon: Icons.globe
        visible: page.view.support.layouts
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Keyboard layouts"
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
