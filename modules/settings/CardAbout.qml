import QtQuick
import qs.common
import qs.services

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
    CardNote { text: About.ready ? "" : "Loading system information…" }
    Fact {
        text: "Sula"
        icon: Icons.sula
        value: Updates.current || (About.sulaRevision ?? "").slice(0, 7)
        note: Updates.error === "local" ? "Update Sula the same way you installed it."
            : Updates.found ? (Updates.version !== "" ? "Version " + Updates.version + " is available" : "A new version is available")
            : Updates.error !== "" ? "Could not check for updates" : Updates.checkedAt ? "Up to date" : "Checking for updates…"
    }
    Fact { text: "Hyprland"; icon: Icons.apps; value: About.hyprlandVersion ?? "" }
    Fact { text: "Quickshell"; icon: Icons.widgets; value: About.quickshellVersion ?? "" }
    Fact { text: "Kernel"; icon: Icons.cpu; value: About.kernelRelease ?? "" }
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
