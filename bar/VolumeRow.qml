import QtQuick
import QtQuick.Layouts
import qs.common

// Icon that mutes (optional), slider and percentage.
RowLayout {
    id: row
    property var nodes: []
    property string iconOn: ""
    property string iconOff: ""
    readonly property var audio: nodes[0]?.audio ?? null
    readonly property bool muted: audio?.muted ?? false
    readonly property bool silent: muted || Math.round((audio?.volume ?? 0) * 100) === 0

    spacing: 10
    Layout.fillWidth: true

    Icon {
        visible: row.iconOn !== ""
        path: row.silent ? row.iconOff : row.iconOn
        color: row.silent ? Theme.dimmed : Theme.text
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
