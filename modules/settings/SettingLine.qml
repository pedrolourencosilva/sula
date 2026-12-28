import QtQuick
import qs.common
import qs.pieces
import qs.common.state
import qs.services

// One setting of a page: its name with the explanation under it, and what sets it at the
// right. Its hover box is as wide as the blocks, and it is as high as what it holds.
Item {
    id: line
    required property var view       // the settings
    property string text: ""
    property string note: ""
    property string value: ""        // dimmed, at the right
    property bool leaves: false      // opens something out of the settings
    property bool unfolds: false     // "›" that turns to "⌄": its choices come out under it
    property bool clickable: true
    property bool usable: true       // false: nothing behind it yet, or nothing to act on now; drawn faded
    property string key: text        // what the search calls it, where two have the same name
    property int tall: 0             // of a control higher than the words; else the words set the height
    property int inset: Theme.settingsInset   // from its sides to what it holds
    property string image: ""        // of an app: its icon
    default property alias control: end.data
    property alias below: under.data   // what comes out under the line
    // The words set the height: a switch or a slider fits in it, so that all lines of one row are as high
    readonly property real closed: Math.max(words.height + 2 * Theme.settingsLinePad, Math.max(end.height, tall) + 2 * Theme.contextPadding)
    signal chosen()

    // What cannot be undone: the first click asks, with this in place of the name, and the second does it (`confirmed`).
    property string asks: ""
    property bool sure: false
    property real askedAt: 0
    signal confirmed()
    onSureChanged: if (sure) { askedAt = Date.now(); doubt.restart(); }
    onPointedChanged: if (!pointed) sure = false
    Timer { id: doubt; interval: 4000; onTriggered: line.sure = false }
    onChosen: {
        if (asks === "") return;
        if (!sure) sure = true;
        else if (Date.now() - askedAt > 400) { sure = false; confirmed(); }   // a double click is not an answer
        else return;
        Cove.tap();
    }

    // For the arrows (MenuKeys)
    property bool picked: false
    property bool turned: false      // what it unfolds is out
    readonly property bool arrow: unfolds
    property bool takesKeys: clickable && usable
    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
    property bool warm: false        // lit by what it holds: that has the pointer or the keys
    readonly property real light: glow.value
    readonly property var inner: [end, under]
    function press() { chosen(); }

    readonly property bool found: view.found === key
    onFoundChanged: if (found) view.reveal(line)
    Component.onCompleted: if (found) view.reveal(line)
    property bool app: false         // of an app: with its icon, the only lines that have one
    readonly property int indent: app ? Theme.menuIndent + 4 : 0   // where the name starts, past it
    readonly property int nest: Theme.settingsMargin               // and what is part of this line, under it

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
            QuickSpring { id: glow; quick: true; target: line.clickable && line.pointed || line.warm || line.found ? 1 : 0 }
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
            visible: line.app && line.image === ""   // an app with none
            x: line.inset
            anchors.verticalCenter: parent.verticalCenter
            path: Icons.apps
            color: BarTone.lit(glow.value)
        }
        AppIcon {
            visible: line.app && line.image !== ""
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
            Label {
                width: parent.width
                text: line.text
                font.weight: Theme.normalWeight
                elide: Text.ElideRight
                color: Qt.alpha(Theme.text, Theme.text.a * (1 - ask.opacity))
                Label {
                    id: ask
                    width: parent.width
                    text: line.asks
                    font.weight: Theme.normalWeight
                    elide: Text.ElideRight
                    opacity: Math.max(0, Math.min(1, asked.value))
                    Spring { id: asked; target: line.sure ? 1 : 0 }
                }
            }
            SettingNote { gap: 2; text: line.note; color: BarTone.lit(glow.value) }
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
            visible: line.leaves || line.unfolds
            anchors.verticalCenter: parent.verticalCenter
            path: line.leaves ? Icons.openIn : Icons.chevronRight
            size: Theme.smallIconSize
            rotation: way.value
            Spring { id: way; moves: true; target: line.turned ? 90 : 0 }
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
