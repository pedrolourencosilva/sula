import QtQuick
import qs.common

// What kyma is running on. A line with nothing to say is left out.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: About.load()

    component Fact: SettingLine {
        view: card.view
        inset: 10
        clickable: false
        visible: value !== ""
    }
    CardNote { text: About.ready ? "" : "Looking…"; topPadding: 8 }
    Fact { text: "Kyma"; icon: Icons.bolt; value: (About.kymaRevision ?? "").slice(0, 7) }
    Fact { text: "Hyprland"; icon: Icons.apps; value: About.hyprlandVersion ?? "" }
    Fact { text: "Quickshell"; icon: Icons.widgets; value: About.quickshellVersion ?? "" }
    Fact { text: "Kernel"; icon: Icons.computer; value: About.kernelRelease ?? "" }
    Repeater {
        model: About.graphics ?? []
        Fact {
            required property var modelData
            text: "Graphics"
            key: "Graphics " + modelData.slot
            icon: Icons.gpu
            value: modelData.device
        }
    }
}
