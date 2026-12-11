import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.common

// Three sections: volume and microphone, output, volume of each app.
Item {
    id: menu

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // Serpantinum's virtual sink and HDMI ports with no screen are left out.
    readonly property var otherSinks: Pipewire.nodes.values.filter(n =>
        n.type === PwNodeType.AudioSink && n !== sink && !n.name.startsWith("serpantinum")
        && !(n.name.includes("HDMI") && !n.description.includes("[")))

    readonly property var streams: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream)
    // One entry per app, even if it plays several sounds: [{ name, nodes }]
    readonly property var apps: {
        const found = [];
        for (const node of streams) {
            const name = node.properties["application.name"] || node.description || node.name;
            const app = found.find(a => a.name === name);
            if (app) app.nodes.push(node);
            else found.push({ name: name, nodes: [node] });
        }
        return found;
    }

    property bool choosingOutput: false

    function sinkName(node) {
        if (!node) return "No output";
        const screen = node.description.match(/\[(.+?)\]/);
        if (screen) return screen[1];
        if (node.name.includes("Speaker")) return "Speakers";
        return node.nickname || node.description;
    }

    // Pipewire only sends the volume of tracked nodes.
    PwObjectTracker {
        objects: [menu.sink, menu.source, ...menu.otherSinks, ...menu.streams].filter(n => n)
    }

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 24

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 2

        VolumeRow {
            nodes: menu.sink ? [menu.sink] : []
            iconOn: Icons.volumeUp
            iconOff: Icons.volumeOff
        }
        VolumeRow {
            visible: menu.source !== null
            nodes: menu.source ? [menu.source] : []
            iconOn: Icons.microphone
            iconOff: Icons.microphoneOff
        }

        ColumnLayout {   // output
            Layout.topMargin: Theme.sectionGap - 2   // looks the same as the gap before the apps
            spacing: 0

            ChoiceRow {
                text: menu.sinkName(menu.sink)
                arrow: menu.otherSinks.length > 0
                turned: menu.choosingOutput
                onChosen: menu.choosingOutput = !menu.choosingOutput
            }
            // The layout jumps to the final size; the spring only moves what is drawn,
            // in step with the glass.
            Item {
                id: list
                Layout.fillWidth: true
                Layout.preferredHeight: menu.choosingOutput ? rows.implicitHeight : 0
                Spring { id: unfold; target: list.Layout.preferredHeight }

                Item {
                    visible: unfold.value > 0.5
                    x: -8   // room for the highlight
                    width: parent.width + 16
                    height: Math.max(0, unfold.value)
                    clip: true

                    ColumnLayout {
                        id: rows
                        x: 8
                        width: parent.width - 16
                        spacing: 2
                        Repeater {
                            model: menu.otherSinks
                            ChoiceRow {
                                required property var modelData
                                text: menu.sinkName(modelData)
                                color: Theme.dimmed
                                onChosen: {
                                    Pipewire.preferredDefaultAudioSink = modelData;
                                    menu.choosingOutput = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {   // apps
            visible: menu.apps.length > 0
            Layout.topMargin: Theme.sectionGap
            spacing: 6
            transform: Translate { y: unfold.value - unfold.target }

            Repeater {
                model: menu.apps
                ColumnLayout {
                    required property var modelData
                    spacing: 0
                    Label { text: modelData.name; color: Theme.dimmed; elide: Text.ElideRight; Layout.fillWidth: true }
                    VolumeRow { nodes: modelData.nodes }
                }
            }
        }
    }

    // Icon that mutes (optional), slider and percentage.
    component VolumeRow: RowLayout {
        id: row
        property var nodes: []
        property string iconOn: ""
        property string iconOff: ""
        readonly property var audio: nodes[0]?.audio ?? null
        readonly property bool muted: audio?.muted ?? false

        spacing: 10
        Layout.fillWidth: true

        Icon {
            visible: row.iconOn !== ""
            path: row.muted ? row.iconOff : row.iconOn
            color: row.muted ? Theme.dimmed : Theme.text
            Layout.preferredWidth: width
            Layout.preferredHeight: height
            MouseArea {
                anchors { fill: parent; margins: -5 }
                onClicked: if (row.audio) row.audio.muted = !row.audio.muted
            }
        }
        Slider {
            Layout.fillWidth: true
            value: row.audio?.volume ?? 0
            active: !row.muted
            onMoved: value => {
                for (const node of row.nodes) if (node.audio) node.audio.volume = value;
            }
        }
        Label {
            text: Math.round((row.audio?.volume ?? 0) * 100)
            color: Theme.dimmed
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: 26
        }
    }

    // A line of text to click.
    component ChoiceRow: Item {
        id: choice
        property string text: ""
        property color color: Theme.text
        property bool arrow: false
        property bool turned: false
        signal chosen()

        Layout.fillWidth: true
        implicitHeight: 28

        Rectangle {
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            radius: 7
            color: Theme.highlight
            opacity: highlight.value
            Spring { id: highlight; target: choiceMouse.containsMouse ? 1 : 0 }
        }
        Label {
            anchors { left: parent.left; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: choice.text
            color: choice.color
            elide: Text.ElideRight
        }
        Label {
            visible: choice.arrow
            anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
            text: "›"
            color: Theme.dimmed
            rotation: turn.value
            Spring { id: turn; target: choice.turned ? 90 : 0 }
        }
        MouseArea {
            id: choiceMouse
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            hoverEnabled: true
            onClicked: choice.chosen()
        }
    }
}
