import QtQuick
import qs.common
import qs.services
import qs.common.state

// The buttons an app puts in its notification, as they arrive and in the list. Side by side with the same width while every name
// fits; else each as wide as its name asks, and what does not fit goes to another line.
Item {
    id: box
    property var actions: []
    property bool usable: true
    signal chosen(var action)

    readonly property int gap: 6
    readonly property var places: {
        const wants = [];
        for (let i = 0; i < buttons.count; i++) wants.push(Math.min(width, buttons.itemAt(i)?.wants ?? 0));
        const equal = (width - (wants.length - 1) * gap) / wants.length;
        const lines = [];
        if (wants.length <= 3 && wants.every(want => want <= equal)) lines.push(wants.map(() => equal));
        else for (const want of wants) {
            const line = lines[lines.length - 1];
            if (line && line.reduce((sum, w) => sum + w + gap, want) <= width) line.push(want);
            else lines.push([want]);
        }
        const found = [];
        lines.forEach((line, row) => {
            const spare = (width - line.reduce((sum, w) => sum + w, (line.length - 1) * gap)) / line.length;   // the line is filled
            let x = 0;
            for (const want of line) {
                found.push(Qt.rect(x, row * (Theme.menuRowHeight + gap), want + spare, Theme.menuRowHeight));
                x += want + spare + gap;
            }
        });
        return found;
    }
    implicitHeight: places.length > 0 ? places[places.length - 1].y + Theme.menuRowHeight : 0

    Repeater {
        id: buttons
        model: box.actions
        Rectangle {
            id: button
            required property var modelData
            required property int index
            readonly property rect at: box.places[index] ?? Qt.rect(0, 0, 0, 0)
            readonly property real wants: name.implicitWidth + 20
            x: at.x; y: at.y; width: at.width; height: at.height
            radius: 7
            color: Theme.highlight

            // For the arrows (MenuKeys)
            property bool picked: false
            readonly property bool takesKeys: box.usable
            readonly property var opener: null
            function press() { Cove.tap(); box.chosen(modelData); }

            Rectangle {
                anchors.fill: parent
                radius: 7
                color: Theme.highlight
                opacity: lit.value
                QuickSpring { id: lit; quick: true; target: mouse.containsMouse && !Menus.keyed || button.picked ? 1 : 0 }
            }
            PressSpring { id: push; held: mouse.pressed }
            Label {
                id: name
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                horizontalAlignment: Text.AlignHCenter
                scale: push.factor
                opacity: push.shade
                text: button.modelData?.text ?? ""
                elide: Text.ElideRight
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                enabled: box.usable
                hoverEnabled: true
                onClicked: button.press()
            }
        }
    }
}
