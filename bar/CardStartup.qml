import QtQuick
import qs.common

// The apps that start with the session.
Column {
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
        text: "Add an app…"
        icon: Icons.more
        usable: StartupApps.ready && !StartupApps.busy
        options: StartupApps.candidates.map(app => ({ value: app.id, name: app.name, icon: app.icon }))
        onDecided: id => StartupApps.add(id)
    }
    CardNote {
        text: StartupApps.error === "" ? "" : StartupApps.error === "sync" ? "Saved. The change takes effect at the next login." : "Could not change startup apps."
    }
}
