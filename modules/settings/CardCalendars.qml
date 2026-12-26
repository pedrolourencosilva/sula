import QtQuick
import Quickshell
import qs.common
import qs.pieces
import qs.services

// The calendars: their names, and the field to add one by its address, which is a secret.
Column {
    id: card
    required property var view
    Component.onCompleted: Agenda.refresh()

    // Those just taken out keep their place, with a way back, until the page is left (PageGeneral)
    readonly property var rows: {
        const list = Agenda.subscriptions.filter(s => !Agenda.removed.some(r => r.id === s.id)).map(s => s.id);
        for (const gone of Agenda.removed.slice().sort((a, b) => a.index - b.index)) list.splice(gone.index, 0, gone.id);
        return list;
    }

    CardList {
        id: list
        Repeater {
            model: ScriptModel { values: card.rows }
            SettingLine {
                id: entry
                required property string modelData
                readonly property bool gone: Agenda.removed.some(r => r.id === modelData)
                readonly property var feed: Agenda.subscriptions.find(s => s.id === modelData) ?? Agenda.removed.find(r => r.id === modelData)
                RowMotion { id: motion; row: entry; still: list.still; fades: still }
                transform: Translate { y: motion.offset }
                opacity: motion.shown
                view: card.view
                key: modelData
                text: feed?.name || "Calendar"
                note: gone ? "Removed" : ""
                clickable: false
                CardCross { visible: !entry.gone; onClicked: Agenda.remove(entry.modelData) }
                CardUndo { visible: entry.gone; onClicked: Agenda.restore(entry.modelData) }
            }
        }
    }
    SettingLine {
        view: card.view
        key: "Add a calendar"
        text: "Add a calendar…"
        unfolds: true
        turned: out
        readonly property bool out: card.view.unfolded === key
        onChosen: { Cove.tap(); card.view.unfolded = out ? "" : key; }
        below: SettingUnfold {
            view: card.view
            out: card.view.unfolded === "Add a calendar"
            width: parent.width
            content: CalendarForm {
                width: parent?.width ?? 0
                onDone: card.view.unfolded = ""
            }
        }
    }
    CardNote { text: Agenda.failed ? "Some calendars failed to load. Check their addresses and your connection." : "" }
}
