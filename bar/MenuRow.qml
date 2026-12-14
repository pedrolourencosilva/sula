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
    property color color: Theme.text
    property bool arrow: false
    property bool turned: false
    property bool active: false   // its right-click menu is open
    property bool clickable: enabled   // only then it lights up under the pointer

    signal chosen()
    signal rightClicked(real x, real y)

    Layout.fillWidth: true
    implicitHeight: Theme.menuRowHeight

    HoverHandler {
        id: hover
        margin: 8
    }
    Rectangle {
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        radius: 7
        color: Theme.highlight
        opacity: highlight.value
        Spring { id: highlight; target: hover.hovered && row.clickable || row.active ? 1 : 0 }
    }
    MouseArea {
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.LeftButton) { if (row.clickable) row.chosen(); }
            else row.rightClicked(e.x - 8, e.y);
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
        Label {
            visible: text !== ""
            text: row.status
            color: Theme.dimmed
            elide: Text.ElideRight
            Layout.maximumWidth: row.width * 0.6
        }
        Label {
            visible: row.arrow
            text: "›"
            color: Theme.dimmed
            rotation: turn.value
            Spring { id: turn; target: row.turned ? 90 : 0 }
        }
    }
}
