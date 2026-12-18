import QtQuick
import qs.common

// What the keyboard types: the layouts, the first one is the one in use. The last one stays.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: KeyboardOptions.refresh()

    CardList {
        Repeater {
            model: KeyboardOptions.configuredLayouts
            SettingLine {
                id: entry
                required property var modelData
                required property int index
                view: card.view
                key: "Layout " + modelData.id
                inset: 10
                text: modelData.name
                icon: Icons.keyboard
                clickable: false
                CardCross {
                    visible: KeyboardOptions.configuredLayouts.length > 1
                    enabled: !KeyboardOptions.busy
                    onClicked: KeyboardOptions.remove(entry.modelData.id, entry.index)
                }
            }
        }
    }
    SettingChoice {
        view: card.view
        key: "Add a layout"
        inset: 10
        text: "Add a layout…"
        icon: Icons.more
        usable: KeyboardOptions.available && KeyboardOptions.catalogReady && !KeyboardOptions.busy && KeyboardOptions.configuredLayouts.length < 4
        options: KeyboardOptions.availableLayouts
            .filter(l => !KeyboardOptions.configuredLayouts.some(c => c.id === l.id))
            .map(l => ({ value: l.id, name: l.name }))
        onPicked: id => KeyboardOptions.add(id)
    }
    CardNote {
        text: KeyboardOptions.error === "" ? "" : KeyboardOptions.error === "custom-keymap"
            ? "Your own keymap file is in use, so kyma leaves the layouts alone." : "That did not work."
    }
}
