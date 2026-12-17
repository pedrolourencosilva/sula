import QtQuick
import Quickshell
import qs.common

// What opens what. Changing the system's defaults has no service yet; the terminal is kyma's own.
SettingCard {
    id: card
    required property var view
    readonly property var kinds: [
        { name: "Browser", icon: Icons.globe, types: ["browser"] },
        { name: "Files", icon: Icons.folder, types: ["inode/directory"] },
        { name: "Images", icon: Icons.image, types: ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp"] },
        { name: "Video", icon: Icons.play, types: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime"] },
        { name: "Text", icon: Icons.file, types: ["text/plain"] }
    ]
    Component.onCompleted: DefaultApps.refresh([].concat(...kinds.map(k => k.types)))

    function opener(types) {
        const found = types[0] === "browser" ? DefaultApps.handler("browser") : DefaultApps.group(types);
        if (!found || DefaultApps.busy) return "";
        if (found.state === "mixed") return "Mixed";
        if (found.state === "none") return "None";
        if (found.state === "unavailable" || found.state === "query" || found.state === "unsupported") return "Unknown";
        return DesktopEntries.byId(found.id.replace(/\.desktop$/, ""))?.name ?? found.id;
    }

    Repeater {
        model: card.kinds
        SettingLine {
            required property var modelData
            view: card.view
            key: "Default " + modelData.name
            inset: 10
            text: modelData.name
            icon: modelData.icon
            value: card.opener(modelData.types)
            clickable: false
        }
    }
    SettingChoice {
        view: card.view
        key: "Default terminal"
        inset: 10
        text: "Terminal"
        icon: Icons.text
        note: "Used by kyma's launcher"
        value: DefaultApps.terminalState === "set" ? DesktopEntries.byId(DefaultApps.terminalId.replace(/\.desktop$/, ""))?.name ?? "" : DefaultApps.terminalState === "missing" ? "Not installed" : "Automatic"
        current: DefaultApps.terminalId
        options: [{ value: "", name: "Automatic" }].concat(DefaultApps.terminals.map(t => ({ value: t.id, name: t.name })))
        onPicked: id => id === "" ? DefaultApps.resetTerminal() : DefaultApps.setTerminal(id)
    }
    CardNote { text: "Changing the others is not ready yet." }
}
