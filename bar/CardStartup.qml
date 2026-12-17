import QtQuick
import qs.common

// The apps that start with the session.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: StartupApps.refresh()

    CardList {
        Repeater {
            model: StartupApps.entries
            SettingLine {
                id: entry
                required property var modelData
                view: card.view
                key: "Startup " + modelData.id
                inset: 10
                text: modelData.name
                note: modelData.enabled ? "" : "Off"
                icon: Icons.apps
                image: modelData.icon ? Launch.iconOf(modelData.icon) : ""
                clickable: false
                CardCross {
                    visible: entry.modelData.managed
                    onClicked: StartupApps.remove(entry.modelData.id)
                }
            }
        }
    }
    SettingChoice {
        view: card.view
        key: "Add an app"
        inset: 10
        text: "Add an app…"
        icon: Icons.more
        usable: StartupApps.ready && !StartupApps.busy
        options: StartupApps.candidates.map(app => ({ value: app.id, name: app.name, image: Launch.iconOf(app.icon) }))
        onPicked: id => StartupApps.add(id)
    }
    CardNote {
        text: StartupApps.error === "" ? "" : StartupApps.error === "sync" ? "Saved, but the session did not take it yet." : "That did not work."
    }
}
