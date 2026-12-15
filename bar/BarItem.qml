import QtQuick
import Quickshell
import qs.common

// A piece of the bar: icon, text, hover highlight, tooltip and clicks.
Item {
    id: item

    property string icon: ""   // a path from Icons
    property string iconSource: ""   // or an image, drawn in one colour
    property real iconTrim: 0   // see Icon.trim
    property Component lead: null   // or something else, before the text
    property string text: ""
    property string tooltip: ""
    property color color: Theme.text
    property bool active: false   // its menu is open
    property int fontWeight: Theme.normalWeight

    signal leftClicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int direction)   // 1 = up, -1 = down

    visible: text !== "" || icon !== "" || iconSource !== ""
    implicitWidth: Math.ceil(content.implicitWidth) + 16
    implicitHeight: Theme.barHeight

    Rectangle {
        anchors { fill: parent; topMargin: 4; bottomMargin: 4 }
        radius: 7
        color: Theme.highlight
        opacity: highlight.value
        Spring { id: highlight; target: mouse.containsMouse || item.active ? 1 : 0 }
    }

    PressSpring {
        id: push
        held: mouse.pressed
        contentSize: content.implicitWidth
        symbol: item.icon
    }
    Row {
        id: content
        scale: push.factor
        readonly property string image: item.iconSource   // inside a Loader, `item` is not this one
        x: 8
        height: parent.height
        spacing: 5

        Icon {
            visible: item.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            path: item.icon
            trim: item.iconTrim
            color: item.color
        }
        Loader {
            active: content.image !== ""
            visible: active
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: MonoIcon { source: content.image }
        }
        Loader {
            active: item.lead !== null
            visible: active
            height: parent.height
            sourceComponent: item.lead
        }
        Label {
            visible: item.text !== ""
            height: parent.height
            text: item.text
            color: item.color
            font.weight: item.fontWeight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property int accumulated: 0

        onClicked: e => {
            tooltipDelay.stop();
            tooltipLoader.active = false;
            if (e.button === Qt.LeftButton) item.leftClicked();
            else if (e.button === Qt.RightButton) item.rightClicked();
            else item.middleClicked();
        }
        // Touchpads send many small steps; only react every 120.
        onWheel: e => {
            accumulated += e.angleDelta.y;
            if (Math.abs(accumulated) >= 120) {
                item.scrolled(accumulated > 0 ? 1 : -1);
                accumulated = 0;
            }
        }
        onContainsMouseChanged: {
            if (containsMouse && item.tooltip !== "" && !item.active) tooltipDelay.restart();
            else { tooltipDelay.stop(); tooltipLoader.active = false; }
        }
    }

    Timer { id: tooltipDelay; interval: 500; onTriggered: tooltipLoader.active = true }

    LazyLoader {
        id: tooltipLoader
        PopupWindow {
            visible: true
            color: "transparent"
            anchor.item: item
            anchor.edges: Edges.Bottom
            anchor.gravity: Edges.Bottom
            implicitWidth: box.width
            implicitHeight: box.height + 6

            ClickGuard {}
            Rectangle {
                id: box
                y: 6
                width: tooltipText.implicitWidth + 20
                height: tooltipText.implicitHeight + 12
                radius: 9
                color: BarTone.panel
                border { width: 1; color: Theme.outline }
                Label { id: tooltipText; anchors.centerIn: parent; text: item.tooltip }
            }
        }
    }
}
