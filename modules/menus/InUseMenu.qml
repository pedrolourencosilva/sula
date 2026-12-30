import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services
import qs.common.state

// The apps that use the microphone, the camera or the screen, and for how long. A click goes to the app's window.
Item {
    id: menu
    signal chosen()

    readonly property var titles: ({ microphone: "Microphone", camera: "Camera", screen: "Screen" })
    readonly property var icons: ({ microphone: Icons.microphone, camera: Icons.camera, screen: Icons.screenShare })
    // Kept while the menu goes: with the last use over, it would empty before it is gone.
    property var uses: InUse.uses
    Component.onCompleted: uses = InUse.uses
    Connections { target: InUse; function onUsesChanged() { if (InUse.uses.length > 0) menu.uses = InUse.uses; } }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    function time(since) {
        const minutes = Math.floor(Math.max(0, clock.date.getTime() - since) / 60000);
        return minutes < 1 ? "Now" : minutes < 60 ? minutes + " min" : Math.floor(minutes / 60) + " h " + minutes % 60 + " min";
    }
    function windowOf(use) {
        const mine = w => w && use.entry && AppNames.entryOf(w.appId)?.id === use.entry.id;
        return Dock.recent.find(mine) ?? ToplevelManager.toplevels.values.find(mine) ?? null;
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: column.implicitHeight + 20

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0
        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            text: "In use"
            font.weight: Theme.strongWeight
        }
        Repeater {
            model: ScriptModel { values: menu.uses; objectProp: "key" }
            MenuRow {
                required property var modelData
                readonly property var target: menu.windowOf(modelData)
                iconSource: modelData.icon
                icon: modelData.icon === "" ? menu.icons[modelData.kind] : ""
                text: modelData.name
                status: menu.titles[modelData.kind] + " · " + menu.time(modelData.since)
                clickable: target !== null
                closes: true
                onChosen: { Dock.go(target); menu.chosen(); }
            }
        }
    }
}
