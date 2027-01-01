import QtQuick
import Quickshell
import qs.common
import qs.pieces
import qs.common.state

// A piece of the bar: icon, text, hover highlight, tooltip and clicks.
Item {
    id: item

    property string icon: ""   // a path from Icons
    property string iconSource: ""   // or an image, drawn in one colour
    // The empty part of the symbol's box beyond 1 px at each side (see Icon.trim): the space between two
    // modules is what is seen, not what the boxes leave. Another symbol slides to its own.
    property real iconTrim: 0
    Spring { id: trimmed; moves: true; target: item.iconTrim; onTargetChanged: if (!item.settled) snap() }
    property Component lead: null   // or something else, before the text
    property string text: ""
    // What the bar does not show already, and never only the name of the item: else none
    property string tooltip: ""
    property int count: -1   // the number in both, for one that changes often: it is there at once, with no fade
    readonly property color ink: parent?.barInk ?? Theme.text
    readonly property color dimmedInk: Qt.alpha(ink, BarTone.barDimmed)
    property color color: ink
    property bool active: false   // its menu is open
    property int fontWeight: Theme.normalWeight

    readonly property alias pressed: mouse.pressed
    signal leftPressed()   // before the click: time to prepare what it opens
    readonly property bool pointed: mouse.containsMouse
    signal leftClicked()
    signal middleClicked()
    signal scrolled(int direction)   // 1 = up, -1 = down

    property bool shown: true   // false leaves the bar

    // On an upright bar it is a column: the symbol, and under it the number with no %, or a name, turned.
    readonly property bool upright: Place.upright
    readonly property Item self: item   // inside a Loader, `item` is not this one
    property bool named: false       // the text is a name
    property real limit: 1000        // and this long at most, upright

    // While the bar is edited, or an option switched in the right click menu, what its options change comes and goes: the width slides and a text of
    // another length fades into the new one. Otherwise everything is in place at once.
    property bool settled: false
    property bool slides: false   // always comes and goes sliding, not only while the bar is edited
    readonly property bool morphs: settled && (Arrange.editing || Arrange.tuning || slides)
    readonly property real full: upright ? Math.ceil(standing.item?.implicitHeight ?? 0) + 12 : Math.ceil(content.implicitWidth) + 16
    property string seen: ""     // the text on screen
    property string former: ""   // the one fading out
    property bool counted: false
    property int keep: 0        // how much of the start both share: it stays where it is
    readonly property bool fading: turn.running
    onTextChanged: {
        const turns = morphs && visible && text.length !== seen.length;
        let same = 0;
        while (same < text.length && text[same] === seen[same]) same++;
        keep = turns && same >= 8 ? same : 0;   // a few letters in common are chance
        former = turns ? seen : "";
        seen = text;
        if (turns) { turn.value = 0; turn.velocity = 0; turn.span = 1; turn.start(); }
    }
    onShownChanged: if (!morphs) presence.snap()
    Component.onCompleted: { seen = text; Qt.callLater(() => item.settled = true); }
    Component.onDestruction: if (counted) Arrange.resizing--
    Spring {
        id: wide; moves: true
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

    readonly property bool present: (text !== "" || icon !== "" || iconSource !== "" || lead !== null) && (shown || wide.value > 0.5)
    visible: present
    opacity: Math.max(0, Math.min(1, 2 * presence.value - 1))
    clip: wide.running || turn.running
    implicitWidth: upright ? Theme.barHeight : Math.ceil(wide.value)
    implicitHeight: upright ? Math.ceil(wide.value) : Theme.barHeight

    Rectangle {
        readonly property int across: item.upright ? 4 : 0
        anchors { fill: parent; topMargin: 4 - across; bottomMargin: 4 - across; leftMargin: across; rightMargin: across }
        radius: 7
        color: BarTone.hover(item.ink)
        opacity: highlight.value
        QuickSpring { id: highlight; quick: true; target: mouse.containsMouse || item.active || (item.parent?.barLit ?? false) ? 1 : 0 }
    }

    PressSpring {
        id: push
        held: mouse.pressed
        contentSize: item.upright ? standing.item?.implicitHeight ?? 0 : content.implicitWidth
        symbol: item.icon
    }
    Loader {
        id: standing
        active: item.upright
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 }
        scale: push.factor
        opacity: push.shade
        sourceComponent: Column {
            spacing: 1
            Icon {
                visible: self.icon !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                path: self.icon
                color: self.color
            }
            Loader {
                active: self.iconSource !== ""
                visible: active
                anchors.horizontalCenter: parent.horizontalCenter
                sourceComponent: MonoIcon { source: self.iconSource }
            }
            Loader {
                active: self.lead !== null
                visible: active
                anchors.horizontalCenter: parent.horizontalCenter
                sourceComponent: self.lead
            }
            Item { visible: self.named && self.text !== "" && (self.icon !== "" || self.lead !== null); width: 1; height: 4 }
            Standing {
                visible: self.named && self.text !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                text: self.text
                color: self.color
                fontWeight: self.fontWeight
                limit: self.limit
            }
            Label {
                visible: !self.named && self.text !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                text: self.text.replace("%", "").trim()
                color: self.color
                font.weight: self.fontWeight
            }
        }
    }
    Row {
        id: content
        visible: !item.upright
        scale: push.factor
        opacity: push.shade
        readonly property string image: item.iconSource   // inside a Loader, `item` is not this one
        x: 8
        height: parent.height
        spacing: 5

        Icon {
            visible: item.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            path: item.icon
            trim: trimmed.value
            color: item.color
        }
        Loader {
            active: content.image !== ""
            visible: active
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: MonoIcon { source: content.image }
        }
        Loader {
            active: item.lead !== null && !item.upright
            visible: active
            height: parent.height
            sourceComponent: item.lead
        }
        Item {   // the text; where it changes, the former end fades out of the place of the new one
            id: words
            visible: item.text !== "" || item.fading
            readonly property string line: item.text   // inside a Loader, `item` is not this one
            readonly property int count: item.count
            readonly property color color: item.color
            readonly property int weight: item.fontWeight
            readonly property bool counts: item.count >= 0 && !item.fading && counter.item !== null
            width: item.text !== "" ? counts ? counter.item.implicitWidth : now.x + now.implicitWidth : 0.01   // a Row skips what has no width
            height: parent.height
            readonly property int split: item.fading ? item.keep : 0
            TextMetrics { id: start; font: now.font; text: item.text.slice(0, words.split) }
            Label {
                visible: words.split > 0
                height: parent.height
                text: start.text
                color: item.color
                font.weight: item.fontWeight
            }
            Loader {
                id: counter
                active: item.count >= 0
                visible: words.counts
                height: parent.height
                sourceComponent: Label { text: words.line; color: words.color; font.weight: words.weight }
            }
            Label {
                id: now
                visible: !words.counts
                x: words.split > 0 ? start.advanceWidth : 0
                height: parent.height
                text: item.text.slice(words.split)
                color: item.color
                font.weight: item.fontWeight
                opacity: item.fading ? Math.max(0, Math.min(1, 2 * turn.value - 1)) : 1
            }
            Label {
                visible: item.fading && item.former !== ""
                x: now.x
                height: parent.height
                text: item.former.slice(words.split)
                color: item.color
                font.weight: item.fontWeight
                opacity: Math.max(0, 1 - 2 * turn.value)
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        visible: item.enabled   // in a BarGroup it is not: turned off alone, it still saw the pointer pass
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton   // the right one is the bar's
        property int accumulated: 0

        onPressed: e => {
            if (e.button !== Qt.LeftButton) return;
            tip.press(() => item.leftPressed());
        }
        onReleased: e => { if (e.button === Qt.LeftButton && !containsMouse) letGo(); }
        onCanceled: letGo()
        function letGo() { tip.drop(); Menus.abandon(); }
        // Taken out of the bar with the button down, Hyprland says it was let go, still in here, and only then that it left: so
        // it is looked at again once that has come. A finger has no pointer to look at.
        onClicked: e => Qt.callLater(take, e.button === Qt.LeftButton, e.source !== Qt.MouseEventNotSynthesized)
        function take(left, touched) {
            if (!containsMouse && !touched) { letGo(); return; }
            tip.then(() => { if (left) item.leftClicked(); else item.middleClicked(); });
        }
        // Touchpads send many small steps; only react every 120.
        onWheel: e => {
            accumulated += e.angleDelta.y;
            if (Math.abs(accumulated) >= 120) {
                item.scrolled(accumulated > 0 ? 1 : -1);
                accumulated = 0;
            }
        }
        onContainsMouseChanged: tip.hover(containsMouse && !item.active)
    }

    Tip { id: tip; item: self; text: item.tooltip; count: item.count }
}
