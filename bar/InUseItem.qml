import QtQuick
import qs.common

// A symbol for each of the microphone, the camera and the screen, only while an app uses it (InUse).
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: row
    required property MenuHost menus
    readonly property color barInk: parent?.barInk ?? Theme.text

    Component { id: inUseMenu; InUseMenu { onChosen: row.menus.close() } }

    component Use: BarItem {
        id: use
        required property string kind
        required property string title
        readonly property var apps: InUse.of(kind)
        slides: true
        // While the bar is edited the microphone stands for all, to have something to drag.
        shown: apps.length > 0 || (Arrange.editing && InUse.available && kind === "microphone" && InUse.uses.length === 0)
        color: apps.length > 0 || !Arrange.editing ? ink : dimmedInk
        tooltip: title + ": " + apps.map(app => app.name).join(", ")
        active: row.menus.openItem === use
        onLeftPressed: row.menus.prepare(use, inUseMenu)
        onLeftClicked: row.menus.toggle(use, inUseMenu)
    }
    Use { kind: "microphone"; title: "Microphone"; icon: Icons.microphone }
    Use { kind: "camera"; title: "Camera"; icon: Icons.camera }
    Use { kind: "screen"; title: "Screen"; icon: Icons.screenShare }
}
