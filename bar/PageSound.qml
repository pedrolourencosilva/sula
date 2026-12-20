import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    property var release: null   // names and what is plugged in are followed while the page is up
    Component.onCompleted: release = AudioDevices.acquire()
    Component.onDestruction: if (release) release()

    component Device: SettingChoice {
        required property string kind
        required property var devices
        required property var device
        view: page.view
        visible: devices.length > 0
        clickable: devices.length > 1
        unfolds: clickable
        value: device?.name ?? ""
        current: device?.id
        options: devices.map(d => ({ value: d.id, name: d.name }))
        onClickableChanged: if (!clickable && view?.unfolded === key) view.unfolded = ""
        onPicked: id => AudioDevices.set(kind, id)
    }

    SettingSection {
        title: "Devices"
        visible: AudioDevices.outputs.length > 0 || AudioDevices.inputs.length > 0
        SettingRows {
            Device {
                text: "Output"
                icon: Icons.speaker
                kind: "output"
                devices: AudioDevices.outputs
                device: AudioDevices.currentOutput
            }
            Device {
                text: "Input"
                icon: Icons.microphone
                kind: "input"
                devices: AudioDevices.inputs
                device: AudioDevices.currentInput
            }
        }
    }
    SettingSection {
        title: "Interface"
        visible: Cove.allowed
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Interface sounds"
                note: "When something is clicked or changed"
                icon: Icons.volumeUp
                usable: Cove.allowed
                on: Cove.interfaceSounds
                // Heard both ways: the line plays before they go off, and again here once they are on.
                onToggled: value => {
                    Cove.setInterfaceSounds(value);
                    if (value) Cove.toggle(true);
                }
            }
            SettingToggle {
                view: page.view
                text: "Notification sound"
                note: "When one arrives"
                icon: Icons.bell
                usable: Cove.allowed
                on: Cove.notificationSounds
                onToggled: value => Cove.setNotificationSounds(value)
            }
            SettingLevel {
                property real dragged: -1   // saved only when let go
                view: page.view
                text: "Their volume"
                icon: Icons.volumeDown
                usable: Cove.allowed
                level_: dragged >= 0 ? dragged : Cove.volume
                onMoved: at => dragged = at
                onSettled: at => {
                    Cove.setVolume(at);
                    dragged = -1;
                    Cove.tap();
                }
            }
        }
    }
}
