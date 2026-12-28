import QtQuick
import qs.common
import qs.common.options

// The shortcuts of Sula: each line ends in its keys, and lights up whole under the pointer, so that it shows whose they are. Only these can be changed; what is in the user's
// own Hyprland config is not touched. Twice as high as the other lists: a few at a time were hard to go through.
Column {
    id: card
    required property var view
    Component.onCompleted: Shortcuts.refresh()

    function whose(collision) {
        return collision?.actionId ? Shortcuts.names[collision.actionId] ?? "another shortcut" : "your Hyprland config";
    }

    CardList {
        most: 2 * Theme.menuListHeight
        Repeater {
            model: Object.keys(Shortcuts.names)
            SettingLine {
                id: entry
                required property string modelData
                readonly property bool changed: Shortcuts.assignments.some(a => a.actionId === modelData)
                view: card.view
                key: "Shortcut " + modelData
                text: Shortcuts.names[modelData]
                note: chip.note
                takesKeys: false   // the arrows go to the keys, and from them to what is beside
                warm: chip.picked || chip.waiting || noKeys.pointed || cross.pointed
                onChosen: chip.toggle()
                CardUndo {   // while the new keys are waited for
                    id: noKeys
                    text: "None"
                    readonly property bool wanted: chip.waiting && chip.value !== "None"
                    visible: opacity > 0.01
                    enabled: wanted
                    opacity: Math.max(0, Math.min(1, come.value))
                    QuickSpring { id: come; quick: true; target: noKeys.wanted ? 1 : 0 }   // the keys beside it change at once
                    onClicked: chip.none()
                }
                KeyChip {
                    id: chip
                    actionId: entry.modelData
                    value: Shortcuts.keysOf(entry.modelData) || (Shortcuts.unsure(entry.modelData) ? "Unknown" : "None")
                    ownerName: card.whose
                    light: entry.light
                }
                CardCross { id: cross; anchors.verticalCenter: parent.verticalCenter; visible: entry.changed; onClicked: Shortcuts.reset(entry.modelData) }
            }
        }
    }
    CardNote {
        text: Shortcuts.error !== "" ? "Could not read the shortcuts."
            : Shortcuts.applyError !== "" ? "Could not save the shortcut. Try again."
            : "Select a shortcut, then press the new keys. Select × to restore the default."
    }
}
