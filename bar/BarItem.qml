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

    property bool shown: true   // false leaves the bar

    // While the bar is edited, what its options change comes and goes: the width slides and a text of
    // another length fades into the new one. Otherwise everything is in place at once.
    property bool settled: false
    readonly property bool morphs: settled && Arrange.editing
    readonly property real full: Math.ceil(content.implicitWidth) + 16
    property string seen: ""     // the text on screen
    property string former: ""   // the one fading out
    property bool counted: false
    readonly property bool fading: turn.running
    onTextChanged: {
        const turns = morphs && text.length !== seen.length;
        former = turns ? seen : "";
        seen = text;
        if (turns) { turn.value = 0; turn.velocity = 0; turn.span = 1; turn.start(); }
    }
    onShownChanged: if (!morphs) presence.snap()
    Component.onCompleted: { seen = text; Qt.callLater(() => item.settled = true); }
    Component.onDestruction: if (counted) Arrange.resizing--
    Spring {
        id: wide
        target: item.shown ? item.full : 0
        onTargetChanged: if (!item.morphs) snap()
        onRunningChanged: {
            if (running === item.counted) return;
            item.counted = running;
            Arrange.resizing += running ? 1 : -1;
        }
    }
    Spring { id: presence; target: item.shown ? 1 : 0 }
    Spring { id: turn; target: 1 }

    visible: (text !== "" || icon !== "" || iconSource !== "") && (shown || wide.value > 0.5)
    opacity: Math.max(0, Math.min(1, 2 * presence.value - 1))
    clip: wide.running || turn.running
    implicitWidth: Math.ceil(wide.value)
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
        Item {   // the text, and the former one fading out of its place
            visible: item.text !== "" || item.fading
            width: item.text !== "" ? now.implicitWidth : 0.01   // a Row skips what has no width
            height: parent.height
            Label {
                id: now
                height: parent.height
                text: item.text
                color: item.color
                font.weight: item.fontWeight
                opacity: item.fading ? Math.max(0, Math.min(1, 2 * turn.value - 1)) : 1
            }
            Label {
                visible: item.fading && item.former !== ""
                height: parent.height
                text: item.former
                color: item.color
                font.weight: item.fontWeight
                opacity: Math.max(0, 1 - 2 * turn.value)
            }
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
            PopupGlass {
                id: box
                y: 6
                width: tooltipText.implicitWidth + 20
                height: tooltipText.implicitHeight + 12
                radius: 9
                tint: BarTone.panel
                Label { id: tooltipText; anchors.centerIn: parent; text: item.tooltip }
            }
        }
    }
}
