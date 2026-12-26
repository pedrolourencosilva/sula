import QtQuick
import qs.common
import qs.modules.menus
import qs.services
import qs.common.state

// A symbol for each of the microphone, the camera and the screen, only while an app uses it (InUse). One button.
BarGroup {
    id: row
    menu: Component { InUseMenu { onChosen: row.menus.close() } }
    tooltip: [["microphone", "Microphone"], ["camera", "Camera"], ["screen", "Screen"]].map(([kind, title]) => {
        const apps = InUse.of(kind);
        return apps.length > 0 ? title + ": " + apps.map(app => app.name).join(", ") : "";
    }).filter(line => line).join("\n")

    component Use: BarItem {
        required property string kind
        readonly property var apps: InUse.of(kind)
        slides: true
        // While the bar is edited the microphone stands for all, to have something to drag.
        shown: apps.length > 0 || (Arrange.editing && InUse.available && kind === "microphone" && InUse.uses.length === 0)
        color: apps.length > 0 || !Arrange.editing ? ink : dimmedInk
    }
    Use { kind: "microphone"; icon: Icons.microphone; iconTrim: 3.5 }
    Use { kind: "camera"; icon: Icons.camera; iconTrim: 1.5 }
    Use { kind: "screen"; icon: Icons.screenShare; iconTrim: 1 }
}
