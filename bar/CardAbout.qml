import QtQuick
import qs.common

// What sula is running on. A line with nothing to say is left out.
SettingRows {
    id: card
    required property var view
    Component.onCompleted: About.load()

    component Fact: SettingLine {
        view: card.view
        clickable: false
        visible: value !== ""
    }
    CardNote { text: About.ready ? "" : "Looking…"; topPadding: 8 }
    Fact { text: "Sula"; icon: Icons.bolt; value: (About.sulaRevision ?? "").slice(0, 7) }
    Fact { text: "Hyprland"; icon: Icons.apps; value: About.hyprlandVersion ?? "" }
    Fact { text: "Quickshell"; icon: Icons.widgets; value: About.quickshellVersion ?? "" }
    Fact { text: "Kernel"; icon: Icons.computer; value: About.kernelRelease ?? "" }
    Repeater {
        model: About.graphics ?? []
        Fact {
            required property int index
            required property var modelData
            text: "Graphics"
            key: index === 0 ? text : "Graphics " + modelData.slot
            icon: Icons.gpu
            value: modelData.device
        }
    }
}
