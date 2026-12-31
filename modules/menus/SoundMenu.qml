import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.common
import qs.pieces
import qs.services

// Three sections: volume and microphone, output and input, volume of each app.
Item {
    id: menu

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // An output with nothing plugged in it is left out.
    readonly property var sinks: Pipewire.nodes.values.filter(n =>
        n.type === PwNodeType.AudioSink && (n === sink || portOf(n)?.availability !== "not available"))

    // The ports of the sound cards, by card and port: whether anything is there, and the screen's name.
    // Pipewire's nodes, as Quickshell gives them, have neither. Read once, as the menu opens.
    property var ports: []
    Process {
        running: true
        command: ["pactl", "-f", "json", "list", "cards"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "") return;   // no pactl: the outputs keep the system's names
                menu.ports = JSON.parse(text).reduce((all, card) => all.concat(Object.entries(card.ports).map(([name, port]) => ({   // no flatMap in this engine
                    card: card.name.replace("alsa_card.", ""), name, availability: port.availability,
                    screen: port.properties["device.product.name"] ?? ""
                }))), []);
            }
        }
    }
    function portOf(node) {
        const route = node.name.match(/__(.+?)__sink$/)?.[1];   // alsa_output.<card>.HiFi__HDMI1__sink
        return route ? ports.find(p => node.name.includes(p.card + ".") && p.name.endsWith("] " + route)) : undefined;
    }

    readonly property var sources: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)
    // With a single microphone there is nothing to choose.
    readonly property bool choosesSource: source !== null && sources.length > 1

    readonly property var streams: Pipewire.nodes.values.filter(n =>
        n.type === PwNodeType.AudioOutStream && n.name !== Cove.streamName)
    // One entry per app, even if it plays several sounds: [{ name, icon, nodes }]
    readonly property var apps: {
        const found = [];
        for (const node of streams) {
            const name = node.properties["application.name"] || node.description || node.name;
            const app = found.find(a => a.name === name);
            if (app) app.nodes.push(node);
            else found.push({ name: name, icon: iconOf(node, name), nodes: [node] });
        }
        return found;
    }

    property string choosing: ""   // the list that is open: "output", "input" or neither

    // The icon an app gives for its sound, or the one it has in the launcher. "" if none.
    function iconOf(node, name) {
        const p = node.properties;
        for (const icon of [p["application.icon-name"], p["application.icon_name"], name.toLowerCase()]) {
            const path = icon ? Quickshell.iconPath(icon, true) : "";
            if (path) return path;
        }
        for (const app of [p["application.process.binary"], name]) {
            const icon = app ? DesktopEntries.heuristicLookup(app)?.icon : "";
            const path = icon ? Quickshell.iconPath(icon, true) : "";
            if (path) return path;
        }
        return "";
    }

    function sinkName(node) {
        if (!node) return "No output";
        const screen = portOf(node)?.screen || node.description.match(/\[(.+?)\]/)?.[1];
        if (screen) return screen;
        if (node.name.includes("Speaker")) return "Speakers";
        return node.nickname || node.description;
    }

    function sourceName(node) { return node ? node.nickname || node.description || node.name : ""; }

    // Pipewire only sends the volume of tracked nodes.
    PwObjectTracker {
        objects: [menu.sink, menu.source, ...menu.streams].filter(n => n)
    }

    // Off the bar each section is a plate of glass (MenuHost); joined to it, all are on one.
    property real apart: 1
    readonly property int between: Math.round(Theme.sectionGap - 2 + (28 - Theme.sectionGap + 2) * Math.max(0, Math.min(1, apart)))   // 10 of each plate and 8 from one to the next
    readonly property var plates: {
        if (apart <= 0.5) return [];
        const part = (item, from, more) => item.visible ? [Qt.rect(0, column.y + item.y + from - 10, width, item.height + more + 20)] : [];
        const grown = output.offset + input.offset;
        return [Qt.rect(0, 0, width, column.y + ways.y - 18)].concat(part(ways, 0, grown), part(programs, grown, 0));
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: column.implicitHeight + 20

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        VolumeRow {
            Layout.preferredHeight: Theme.menuRowHeight
            output: true
            nodes: menu.sink ? [menu.sink] : []
            iconOn: Icons.volumeUp
            iconOff: Icons.volumeOff
        }
        VolumeRow {
            visible: menu.source !== null
            Layout.preferredHeight: Theme.menuRowHeight
            nodes: menu.source ? [menu.source] : []
            iconOn: Icons.microphone
            iconOff: Icons.microphoneOff
        }

        ColumnLayout {   // output and input
            id: ways
            Layout.topMargin: menu.between   // looks the same as the gap before the apps
            spacing: 0

            DevicePicker {
                id: output
                key: "output"
                icon: Icons.speaker
                // Two names need telling apart; alone, the name of the output is enough.
                title: menu.choosesSource ? "Output" : ""
                current: menu.sinkName(menu.sink)
                node: menu.sink
                nodes: menu.sinks
                nameOf: menu.sinkName
                onPicked: node => Pipewire.preferredDefaultAudioSink = node
            }
            DevicePicker {
                id: input
                visible: menu.choosesSource
                transform: Translate { y: output.offset }
                key: "input"
                icon: Icons.input
                title: "Input"
                current: menu.sourceName(menu.source)
                node: menu.source
                nodes: menu.sources
                nameOf: menu.sourceName
                onPicked: node => Pipewire.preferredDefaultAudioSource = node
            }
        }

        ColumnLayout {   // apps
            id: programs
            visible: menu.apps.length > 0
            Layout.topMargin: menu.between
            spacing: 0
            transform: Translate { y: output.offset + input.offset }

            Repeater {
                model: menu.apps
                ColumnLayout {
                    required property var modelData
                    spacing: 0
                    Label { visible: modelData.icon === ""; text: modelData.name; color: Theme.dimmed; elide: Text.ElideRight; Layout.fillWidth: true }
                    VolumeRow { nodes: modelData.nodes; appIcon: modelData.icon; appName: modelData.name; Layout.preferredHeight: Theme.menuRowHeight }
                }
            }
        }
    }

    // The device in use; clicking it unfolds them all.
    component DevicePicker: ColumnLayout {
        id: picker
        property string key: ""
        property string icon: ""
        property string title: ""   // empty = only the name of the device
        property string current: ""
        property var node: null
        property var nodes: []
        readonly property bool choice: nodes.some(one => one !== node)
        property var nameOf: node => ""
        readonly property real offset: visible ? list.offset : 0
        signal picked(var node)

        Layout.fillWidth: true
        spacing: 0

        MenuRow {
            icon: picker.icon
            text: picker.title || picker.current
            status: picker.title ? picker.current : ""
            arrow: picker.choice
            clickable: arrow   // with nothing else to choose, it only shows
            turned: list.open
            onChosen: menu.choosing = list.open ? "" : picker.key
        }
        Unfold {
            id: list
            open: menu.choosing === picker.key && picker.choice
            contentHeight: rows.implicitHeight

            ColumnLayout {
                id: rows
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                Repeater {
                    model: picker.nodes
                    MenuRow {
                        required property var modelData
                        text: picker.nameOf(modelData)
                        inUse: modelData === picker.node
                        closes: true
                        onChosen: {
                            picker.picked(modelData);
                            menu.choosing = "";
                        }
                    }
                }
            }
        }
    }
}
