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
    property color color: Ink.of(this).text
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
        color: Ink.of(this).highlight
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
            sourceComponent: Icon { path: row.icon; color: row.color }
        }
        Loader {
            active: row.iconSource !== ""
            visible: active
            sourceComponent: IconImage { implicitSize: 16; source: row.iconSource; opacity: row.enabled ? 1 : 0.4 }
        }
        Label {
            text: row.text
            color: row.color
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        StatusText {
            text: row.status
            Layout.preferredWidth: implicitWidth
            Layout.maximumWidth: row.width * 0.6
        }
        Label {
            visible: row.arrow
            text: "›"
            color: Ink.of(this).dimmed
            rotation: turn.value
            Spring { id: turn; target: row.turned ? 90 : 0 }
        }
    }
}
