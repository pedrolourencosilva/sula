import QtQuick
import qs.common
import Quickshell
import qs.common.options
import qs.pieces

// What the keyboard types: the layouts, the first one is the one in use. The last one stays.
Column {
    id: card
    required property var view
    Component.onCompleted: KeyboardOptions.refresh()

    CardList {
        id: list
        ready: KeyboardOptions.available
        Repeater {
            model: ScriptModel { values: KeyboardOptions.configuredLayouts; objectProp: "id" }
            SettingLine {
                id: entry
                required property var modelData
                required property int index
                RowMotion { id: motion; row: entry; still: list.still; fades: still }
                transform: Translate { y: motion.offset }
                opacity: motion.shown
                view: card.view
                key: "Layout " + modelData.id
                text: modelData.name
                clickable: false
                CardCross {
                    visible: opacity > 0.01
                    opacity: Math.max(0, Math.min(1, more.value))
                    Spring { id: more; target: KeyboardOptions.configuredLayouts.length > 1 ? 1 : 0 }
                    enabled: !KeyboardOptions.busy
                    onClicked: KeyboardOptions.remove(entry.modelData.id, entry.index)
                }
            }
        }
    }
    SettingChoice {
        view: card.view
        key: "Add a layout"
        text: "Add a layout…"
        usable: KeyboardOptions.available && KeyboardOptions.catalogReady && !KeyboardOptions.busy && KeyboardOptions.configuredLayouts.length < 4
        options: KeyboardOptions.availableLayouts
            .filter(l => !KeyboardOptions.configuredLayouts.some(c => c.id === l.id))
            .map(l => ({ value: l.id, name: l.name }))
        onDecided: id => KeyboardOptions.add(id)
    }
    CardNote {
        text: KeyboardOptions.error === "" ? "" : KeyboardOptions.error === "custom-keymap"
            ? "A custom keyboard map controls your layouts. Edit it to make changes." : "Could not change the layouts. Try again."
    }
}
