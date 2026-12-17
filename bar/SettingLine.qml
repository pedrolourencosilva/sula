import QtQuick
import qs.common

// One setting of a page: an icon, its name with the explanation under it, and what sets it at the
// right. Its hover box is as wide as the blocks, and it is as high as what it holds.
Item {
    id: line
    required property var view       // the settings
    property string text: ""
    property string note: ""
    property string icon: ""
    property string value: ""        // dimmed, at the right
    property bool chevron: false     // "›": leaves the page
    property bool clickable: true
    default property alias control: end.data
    signal chosen()

    readonly property bool found: view.found === text
    onFoundChanged: if (found) view.reveal(line)
    Component.onCompleted: if (found) view.reveal(line)
    readonly property int indent: Theme.menuIndent + 4   // where every name starts, past the icon

    width: parent?.width ?? 0
    height: Math.max(words.height, end.height) + 2 * Theme.settingsLinePad

    Rectangle {
        id: lit
        anchors.fill: parent
        radius: Theme.menuRadius
        color: Theme.highlight
        opacity: glow.value
        transform: Scale { origin.y: lit.height / 2; yScale: push.factor }
        Spring { id: glow; target: line.clickable && line.enabled && mouse.containsMouse || line.found ? 1 : 0 }
        PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: line.clickable
        hoverEnabled: true
        onClicked: line.chosen()
    }
    Icon {
        x: Theme.settingsInset
        anchors.verticalCenter: parent.verticalCenter
        path: line.icon
        color: line.enabled ? Theme.text : Theme.disabled
    }
    Column {
        id: words
        x: Theme.settingsInset + line.indent
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Label { text: line.text; font.weight: Theme.strongWeight; color: line.enabled ? Theme.text : Theme.disabled }
        Label { visible: text !== ""; text: line.note; color: line.enabled ? Theme.dimmed : Theme.disabled }
    }
    Row {
        id: end
        anchors { right: parent.right; rightMargin: Theme.settingsInset; verticalCenter: parent.verticalCenter }
        spacing: 10
    }
    Label {
        anchors { right: end.left; rightMargin: end.width > 0 ? 10 : 0; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, line.width / 2)
        visible: text !== ""
        text: line.value
        color: Theme.dimmed
        elide: Text.ElideMiddle
    }
    Label {
        parent: end
        visible: line.chevron
        anchors.verticalCenter: parent?.verticalCenter
        text: "›"
        font.pixelSize: Theme.largeFontSize
        color: Theme.dimmed
    }
}
