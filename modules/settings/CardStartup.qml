import QtQuick
import Quickshell
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The apps that start with the session.
Column {
    id: card
    required property var view
    Component.onCompleted: StartupApps.refresh()

    CardList {
        Repeater {
            model: ScriptModel { values: StartupApps.entries.map(app => app.id) }
            SettingLine {   // a switch; those added here can also go
                id: entry
                required property string modelData
                readonly property var app: StartupApps.entries.find(app => app.id === modelData) ?? null
                view: card.view
                key: "Startup " + modelData
                text: app?.name ?? ""
                icon: Icons.apps
                image: app?.icon ? Launch.iconOf(app.icon) : ""
                onChosen: {
                    if (!app) return;
                    Cove.toggle(!app.enabled);
                    StartupApps.setOn(modelData, !app.enabled);
                }
                CardCross {
                    anchors.verticalCenter: parent?.verticalCenter
                    visible: entry.app?.managed ?? false
                    onClicked: StartupApps.remove(entry.modelData)
                }
                Switch {
                    anchors.verticalCenter: parent?.verticalCenter
                    on: entry.app?.enabled ?? false
                    activeColor: Theme.settingsAccent()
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
        text: StartupApps.error === "" ? "" : StartupApps.error === "sync" ? "Saved. Changes take effect next time you log in." : "Could not change startup apps. Try again."
    }
}
