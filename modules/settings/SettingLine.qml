import QtQuick
import qs.common
import qs.pieces
import qs.common.state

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
    property bool unfolds: false     // "⌄": its choices come out under it
    property bool clickable: true
    property bool usable: true       // false: nothing behind it yet, or nothing to act on now; drawn faded
    property string key: text        // what the search calls it, where two have the same name
    property int tall: 0             // of a control higher than the words; else the words set the height
    property int inset: Theme.settingsInset   // from its sides to what it holds
    property string image: ""        // in place of the icon: an app's own
    default property alias control: end.data
    property alias below: under.data   // what comes out under the line
    // The words set the height: a switch or a slider fits in it, so that all lines of one row are as high
    readonly property real closed: Math.max(words.height + 2 * Theme.settingsLinePad, Math.max(end.height, tall) + 2 * Theme.contextPadding)
    signal chosen()

    // For the arrows (MenuKeys)
    property bool picked: false
    property bool turned: false      // what it unfolds is out
    readonly property bool arrow: unfolds
    readonly property bool takesKeys: clickable && usable
    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
    readonly property var inner: [end, under]
    function press() { chosen(); }

    readonly property bool found: view.found === key
    onFoundChanged: if (found) view.reveal(line)
    Component.onCompleted: if (found) view.reveal(line)
    readonly property int indent: Theme.menuIndent + 4   // where every name starts, past the icon

    width: parent?.width ?? 0
    height: closed + under.height
    enabled: usable
    opacity: usable ? 1 : Theme.disabled.a

    Item {
        id: face
        width: parent.width
        height: line.closed
        Rectangle {
            id: lit
            anchors.fill: parent
            radius: Theme.menuRadius
            color: Theme.highlight
            opacity: glow.value
            transform: Scale { origin.y: lit.height / 2; yScale: push.factor }
            QuickSpring { id: glow; quick: true; target: line.clickable && line.pointed || line.found ? 1 : 0 }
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
            visible: line.image === ""
            x: line.inset
            anchors.verticalCenter: parent.verticalCenter
            path: line.icon
            color: BarTone.lit(glow.value)
        }
        AppIcon {
            visible: line.image !== ""
            x: line.inset
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.iconSize
            height: width
            zoom: Settings.zoom
            source: line.image
        }
        Column {
            id: words
            x: line.inset + line.indent
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, (readout.visible ? readout.x : end.x) - x - end.spacing)
            spacing: 2
            Label { width: parent.width; text: line.text; font.weight: Theme.normalWeight; elide: Text.ElideRight }
            Label { visible: text !== ""; width: parent.width; text: line.note; color: BarTone.lit(glow.value); wrapMode: Text.Wrap }
        }
        Row {
            id: end
            anchors { right: parent.right; rightMargin: line.inset; verticalCenter: parent.verticalCenter }
            spacing: Theme.settingsLinePad
        }
        Label {
            id: readout
            anchors { right: end.left; rightMargin: end.width > 0 ? end.spacing : 0; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, line.width / 2)
            visible: text !== "" && opacity > 0
            color: BarTone.lit(glow.value)
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignRight
            opacity: Math.max(0, Math.min(1, arrived.value))
            Spring { id: arrived; target: line.value !== "" ? 1 : 0 }
            // Keep the old value available to draw while it fades away.
            Component.onCompleted: text = line.value
            Connections {
                target: line
                function onValueChanged() { if (line.value !== "") readout.text = line.value; }
            }
        }
        Icon {
            parent: end
            visible: line.chevron || line.unfolds
            anchors.verticalCenter: parent.verticalCenter
            path: Icons.chevronRight
            size: Theme.smallIconSize
            rotation: line.unfolds ? 90 : 0
            color: BarTone.lit(glow.value)
        }
    }
    Item {
        id: under
        y: line.closed
        width: parent.width
        height: childrenRect.height
    }
}
