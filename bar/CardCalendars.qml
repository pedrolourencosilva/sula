import QtQuick
import qs.common

// The calendars: their names, and the field to add one by its address, which is a secret.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: Agenda.refresh()

    CardList {
        Repeater {
            model: Agenda.subscriptions
            SettingLine {
                id: entry
                required property var modelData
                view: card.view
                key: modelData.id
                inset: 10
                text: modelData.name || "Calendar"
                icon: Icons.calculate
                clickable: false
                CardCross { onClicked: Agenda.remove(entry.modelData.id) }
            }
        }
    }
    SettingLine {
        view: card.view
        key: "Add a calendar"
        inset: 10
        text: "Add a calendar…"
        icon: Icons.more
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
    CardNote { text: Agenda.failed ? "Some calendars could not be read." : "" }
}
