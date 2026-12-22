import QtQuick
import QtQuick.Layouts
import qs.common

// Icon that mutes (optional), slider and percentage.
RowLayout {
    id: row
    property var nodes: []
    property bool output: false
    property string iconOn: ""
    property string iconOff: ""
    property string appIcon: ""   // an image, instead of those two
    readonly property var audio: nodes[0]?.audio ?? null
    readonly property bool muted: audio?.muted ?? false
    readonly property bool silent: muted || Math.round((audio?.volume ?? 0) * 100) === 0

    spacing: 10
    Layout.fillWidth: true

    function toggleMute() {
        if (!audio) return;
        const mute = !muted;
        for (const node of nodes) if (node.audio) node.audio.muted = mute;
        Cove.toggle(!mute);
    }

    Icon {
        visible: row.iconOn !== ""
        path: row.silent ? row.iconOff : row.iconOn
        color: row.silent ? Theme.dimmed : Theme.text
        Layout.preferredWidth: width
        Layout.preferredHeight: height
        MouseArea {
            anchors { fill: parent; margins: -5 }
            onClicked: row.toggleMute()
        }
    }
    Loader {
        active: row.appIcon !== ""
        visible: active
        Layout.preferredWidth: Theme.iconSize
        Layout.preferredHeight: Theme.iconSize
        sourceComponent: MonoIcon {
            source: row.appIcon
            opacity: row.silent ? 0.5 : 1
            MouseArea {
                anchors { fill: parent; margins: -5 }
                onClicked: row.toggleMute()
            }
        }
    }
    Slider {
        id: slider
        Layout.fillWidth: true
        value: row.audio?.volume ?? 0
        active: !row.muted
        onMoved: value => {
            const changed = row.nodes.some(node => node.audio && node.audio.volume !== value);
            for (const node of row.nodes) if (node.audio) node.audio.volume = value;
            if (changed && (!row.output || (!row.muted && value > 0))) Cove.level();
        }
    }
    Counted {
        count: Math.round((row.audio?.volume ?? 0) * 100)
        text: count
        held: slider.held
        color: Theme.dimmed
        toRight: true
        Layout.preferredWidth: 26
    }
}
