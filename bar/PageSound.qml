import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    property var release: null   // names and what is plugged in are followed while the page is up
    Component.onCompleted: release = AudioDevices.acquire()
    Component.onDestruction: if (release) release()

    component Devices: SettingTile {
        property var current: null
        property var devices: []
        property string rest   // what it says with no device to name
        view: page.view
        across: 2
        note: current?.name ?? rest
        usable: devices.length > 0
        open: page.view.opened === text
        onChosen: page.view.opened = open ? "" : text
    }
    component List: SettingUnfold {
        id: under
        property string name
        property string kind
        property var current: null
        property var devices: []
        view: page.view
        out: page.view.opened === name
        width: parent?.width ?? 0
        lead: Theme.settingsTileGap
        content: SettingCard {
            ChoiceList {
                width: parent?.width ?? 0
                options: under.devices.map(d => ({ value: d.id, name: d.name }))
                current: under.current?.id
                onChosen: id => {
                    AudioDevices.set(under.kind, id);
                    page.view.opened = "";
                }
            }
        }
    }

    SettingSection {
        title: "Devices"
        Column {
            width: parent.width
            SettingTiles {
                Devices { text: "Output"; rest: "Where sound plays"; icon: Icons.speaker; devices: AudioDevices.outputs; current: AudioDevices.currentOutput }
                Devices { text: "Input"; rest: "What hears you"; icon: Icons.volumeUp; devices: AudioDevices.inputs; current: AudioDevices.currentInput }
            }
            List { name: "Output"; kind: "output"; devices: AudioDevices.outputs; current: AudioDevices.currentOutput }
            List { name: "Input"; kind: "input"; devices: AudioDevices.inputs; current: AudioDevices.currentInput }
        }
    }
    SettingSection {
        title: "Interface"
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
