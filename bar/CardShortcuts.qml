import QtQuick
import qs.common

// The shortcuts of kyma: each line ends in its keys. Only these can be changed; what is in the user's
// own Hyprland config is not touched.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: Shortcuts.refresh()

    readonly property var names: ({
        launcher: "Launcher", clipboard: "Clipboard", wallpapers: "Wallpapers", control: "Control centre",
        network: "Network", media: "Media", calendar: "Calendar", settings: "Settings",
        switcher: "Next window", "switcher-back": "Previous window", screenshot: "Screenshot", "color-picker": "Colour picker"
    })
    readonly property var keyNames: ({ space: "Space", return: "Return", tab: "Tab", backspace: "Backspace", print: "Print",
        left: "←", right: "→", up: "↑", down: "↓", prior: "Page up", next: "Page down", home: "Home", end: "End",
        insert: "Insert", delete: "Delete", menu: "Menu" })

    function keysOf(id) {
        const bind = Shortcuts.bindings.find(b => b.actionId === id && !b.inSubmap);
        if (!bind) return "None";
        const key = card.keyNames[bind.key] ?? bind.key.toUpperCase();
        return bind.modifiers.concat([key]).join(" + ");
    }
    function whose(collision) {
        return collision?.actionId ? card.names[collision.actionId] ?? "another shortcut" : "something of yours";
    }

    CardList {
        Repeater {
            model: Object.keys(card.names)
            SettingLine {
                id: entry
                required property string modelData
                readonly property bool changed: Shortcuts.assignments.some(a => a.actionId === modelData)
                view: card.view
                key: "Shortcut " + modelData
                inset: 10
                text: card.names[modelData]
                note: chip.note
                icon: Icons.keyboard
                clickable: false
                KeyChip {
                    id: chip
                    actionId: entry.modelData
                    value: card.keysOf(entry.modelData)
                    ownerName: card.whose
                }
                CardCross { visible: entry.changed; onClicked: Shortcuts.reset(entry.modelData) }
            }
        }
    }
    CardNote {
        text: Shortcuts.error !== "" ? "The shortcuts could not be read."
            : Shortcuts.applyError !== "" ? "That did not work."
            : "Click the keys, then press the new ones. The cross gives back the first ones."
    }
}
