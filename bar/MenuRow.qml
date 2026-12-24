import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.common

// A line of a menu to click: icon (optional), text, a short status and an arrow.
Item {
    id: row

    property string text: ""
    property string status: ""
    property string icon: ""         // a path from Icons
    property string iconSource: ""   // or an app's icon
    property Component lead: null    // or something else in its place
    property string mark: ""         // an icon at the end
    property color color: Theme.text
    readonly property color ink: BarTone.raise(color, highlight.value)       // under the pointer
    readonly property color dimmedInk: BarTone.lit(highlight.value)
    property bool arrow: false
    property bool turned: false
    property bool active: false   // its right-click menu is open
    property bool clickable: enabled   // only then it lights up under the pointer

    property bool tapSound: true   // off for switches and rows with only a right-click action

    signal chosen()
    signal rightClicked(real x, real y)

    Layout.fillWidth: true
    implicitHeight: Theme.menuRowHeight

    HoverHandler {
        id: hover
        margin: 8
    }
    Rectangle {
        id: pressHighlight
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        radius: 7
        color: Theme.highlight
        opacity: highlight.value
        transform: Scale {
            origin.y: pressHighlight.height / 2
            yScale: push.factor
        }
        PressSpring { id: push; held: mouse.pressed && row.clickable; heldScale: Theme.menuPressScale }
        Spring { id: highlight; target: hover.hovered && row.clickable || row.active ? 1 : 0 }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) { row.rightClicked(e.x - 8, e.y); return; }
            if (!row.clickable) return;
            if (row.tapSound) Cove.tap();
            row.chosen();
        }
    }

    RowLayout {
        anchors { fill: parent; rightMargin: 2 }
        spacing: 10

        Loader {
            active: row.icon !== ""
            visible: active
            Layout.preferredWidth: Theme.iconSize    // a Shape's own size is not the icon's
            Layout.preferredHeight: Theme.iconSize
            sourceComponent: Icon { path: row.icon; color: row.ink }
        }
        Loader {
            active: row.iconSource !== ""
            visible: active
            sourceComponent: IconImage { implicitSize: 16; source: row.iconSource; opacity: row.enabled ? 1 : 0.4 }
        }
        Loader {
            active: row.lead !== null
            visible: active
            sourceComponent: row.lead
        }
        Label {
            text: row.text
            color: row.ink
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        StatusText {
            text: row.status
            color: row.dimmedInk
            Layout.preferredWidth: implicitWidth
            Layout.maximumWidth: row.width * 0.6
        }
        Loader {
            active: row.mark !== ""
            visible: active
            Layout.preferredWidth: Theme.iconSize
            Layout.preferredHeight: Theme.iconSize
            sourceComponent: Icon { path: row.mark; color: row.ink }
        }
        Label {
            visible: row.arrow
            text: "›"
            color: row.dimmedInk
            rotation: turn.value
            Spring { id: turn; moves: true; target: row.turned ? 90 : 0 }
        }
    }
}
