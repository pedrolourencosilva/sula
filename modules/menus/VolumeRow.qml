import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Icon that mutes (optional), slider and percentage.
RowLayout {
    id: row
    property var nodes: []
    property bool output: false
    property string iconOn: ""
    property string iconOff: ""
    property string appIcon: ""   // an image, instead of those two
    property string appName: ""   // whose icon it is, for its label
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

    Item {   // mutes: the box says that it can be clicked
        id: mute
        visible: row.iconOn !== "" || row.appIcon !== ""
        Layout.preferredWidth: Theme.iconSize
        Layout.preferredHeight: Theme.iconSize + Theme.iconSize % 2   // even, as in Icon

        Rectangle {
            anchors { centerIn: parent; alignWhenCentered: false }
            width: Theme.iconSize + 10
            height: width
            radius: 7
            color: Theme.highlight
            opacity: lit.value
            QuickSpring { id: lit; quick: true; target: muteMouse.containsMouse && !Menus.keyed ? 1 : 0 }
        }
        PressSpring { id: push; held: muteMouse.pressed; contentSize: Theme.iconSize; symbol: row.appIcon === "" ? row.iconOn : "" }
        Loader {
            anchors { centerIn: parent; alignWhenCentered: false }
            scale: push.factor
            opacity: push.shade
            sourceComponent: row.appIcon !== "" ? own : symbol
            Component {
                id: symbol
                Icon { path: row.silent ? row.iconOff : row.iconOn; color: row.silent ? Theme.dimmed : Theme.text }
            }
            Component { id: own; MonoIcon { source: row.appIcon; opacity: row.silent ? 0.5 : 1 } }
        }
        MouseArea {
            id: muteMouse
            anchors { fill: parent; margins: -5 }
            hoverEnabled: true
            onContainsMouseChanged: tip.hover(containsMouse)
            onClicked: row.toggleMute()
        }
        Tip { id: tip; item: mute; text: row.appIcon !== "" ? row.appName : "" }
    }
    Slider {
        id: slider
        Layout.fillWidth: true
        value: row.audio?.volume ?? 0
        active: !row.muted
        onPressed: row.toggleMute()
        onMoved: value => {
            const changed = row.nodes.some(node => node.audio && node.audio.volume !== value);
            for (const node of row.nodes) if (node.audio) node.audio.volume = value;
            if (changed && (!row.output || (!row.muted && value > 0))) Cove.level();
        }
    }
    Label {
        text: Math.round((row.audio?.volume ?? 0) * 100)
        color: Theme.dimmed
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 26
    }
}
