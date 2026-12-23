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
    // What the bar does not show already, and never only the name of the item: else none (Pedro, 2026-12-23)
    property string tooltip: ""
    property string told: ""   // the last one: it is what goes away when there is none any more
    onTooltipChanged: if (tooltip !== "") told = tooltip; else { tooltipDelay.stop(); tooltipLoader.wanted = false; }
    property int count: -1   // the number in both that turns as it changes (Counted)
    readonly property color ink: parent?.barInk ?? Theme.text
    readonly property color dimmedInk: Qt.alpha(ink, Theme.dimmed.a)
    property color color: ink
    property bool active: false   // its menu is open
    property int fontWeight: Theme.normalWeight

    readonly property alias pressed: mouse.pressed
    signal leftPressed()   // before the click: time to prepare what it opens
    signal leftClicked()
    signal middleClicked()
    signal scrolled(int direction)   // 1 = up, -1 = down

    property bool shown: true   // false leaves the bar

    // On an upright bar it is a column: the symbol, and under it the number with no %, or a name, turned.
    readonly property bool upright: Place.upright
    readonly property Item self: item   // inside a Loader, `item` is not this one
    property bool named: false       // the text is a name
    property real limit: 1000        // and this long at most, upright

    // While the bar is edited, what its options change comes and goes: the width slides and a text of
    // another length fades into the new one. Otherwise everything is in place at once.
    property bool settled: false
    property bool slides: false   // always comes and goes sliding, not only while the bar is edited
    readonly property bool morphs: settled && (Arrange.editing || slides)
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
        color: Theme.highlight
        opacity: highlight.value
        Spring { id: highlight; target: mouse.containsMouse || item.active ? 1 : 0 }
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
            Counted {
                visible: !self.named && self.text !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                text: self.text.replace("%", "").trim()
                count: self.count
                color: self.color
                fontWeight: self.fontWeight
            }
        }
    }
    Row {
        id: content
        visible: !item.upright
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
                sourceComponent: Counted { text: words.line; count: words.count; color: words.color; fontWeight: words.weight }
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
            tooltipDelay.stop();
            if (tooltipLoader.active) { tooltipLoader.empty = true; cleared.start(); }
            else item.leftPressed();
        }
        onReleased: e => { if (e.button === Qt.LeftButton && !containsMouse) letGo(); }
        onCanceled: letGo()
        function letGo() { cleared.stop(); tooltipLoader.active = false; Menus.abandon(); }
        onClicked: e => {
            tooltipDelay.stop();
            tooltipLoader.wanted = false;
            if (e.button === Qt.LeftButton) {
                if (cleared.running) cleared.clicked = true;   // it opens as soon as the label is gone
                else item.leftClicked();
            }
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
            if (containsMouse && item.tooltip !== "" && !item.active) {
                if (tooltipLoader.active && !tooltipLoader.empty) tooltipLoader.wanted = true;   // still going: it turns back
                else tooltipDelay.restart();
            }
            else { tooltipDelay.stop(); tooltipLoader.wanted = false; }
        }
    }

    // The menu's glass takes a picture of the screen as it is made: the label has to be off it first. Hyprland
    // fades a closed popup out for longer than a click may wait, so it is emptied, and closed once that is drawn.
    Timer {
        id: cleared
        property bool clicked: false
        interval: 40
        onRunningChanged: if (running) clicked = false
        onTriggered: { tooltipLoader.active = false; item.leftPressed(); if (clicked) item.leftClicked(); }
    }
    Timer { id: tooltipDelay; interval: 500; onTriggered: { tooltipLoader.empty = false; tooltipLoader.wanted = true; tooltipLoader.active = true; } }

    function putAway() { if (!tooltipLoader.wanted) tooltipLoader.active = false; }
    LazyLoader {
        id: tooltipLoader
        property bool empty: false
        property bool wanted: false   // false: it goes back into the piece, and is closed there
        PopupWindow {
            visible: true
            color: "transparent"
            anchor.item: item
            // On the inner side of the bar
            readonly property int inwards: ({ bottom: Edges.Top, left: Edges.Right, right: Edges.Left })[Place.bar] ?? Edges.Bottom
            anchor.edges: inwards
            anchor.gravity: inwards
            // As wide as it may get: the box changes inside it
            implicitWidth: Math.ceil(Math.max(box.width, widest.advanceWidth + 20)) + (Place.upright ? 6 : 0)
            implicitHeight: box.height + (Place.upright ? 0 : 6)
            TextMetrics { id: widest; font: tooltipText.font; text: item.count < 0 ? "" : item.told.replace(String(item.count), "100") }
            Spring {
                id: out
                property bool begun: false   // a spring is made where its target is: this one has to come out
                target: begun && tooltipLoader.wanted && (box.ready || late.done) ? 1 : 0
                onRunningChanged: if (!running) Qt.callLater(item.putAway)
            }
            Component.onCompleted: Qt.callLater(() => out.begun = true)
            Timer { id: late; property bool done: false; interval: 120; running: true; onTriggered: done = true }   // no picture came
            Connections {   // it was let go before it had begun to come out
                target: tooltipLoader
                function onWantedChanged() { if (!out.running && out.value === 0) Qt.callLater(item.putAway); }
            }

            ClickGuard {}
            PopupGlass {
                id: box
                visible: !tooltipLoader.empty
                readonly property rect spot: Place.box(Place.bar, ((Place.upright ? parent.height : parent.width) - (Place.upright ? height : width)) / 2, 6,
                    Place.upright ? height : width, Place.upright ? width : height, parent.width, parent.height)
                x: spot.x
                y: spot.y
                opacity: Math.max(0, Math.min(1, out.value))
                transformOrigin: ({ bottom: Item.Bottom, left: Item.Left, right: Item.Right })[Place.bar] ?? Item.Top
                scale: 0.7 + 0.3 * out.value   // as the right click menus
                width: tooltipText.implicitWidth + 20
                height: tooltipText.implicitHeight + 12
                radius: 9
                tint: BarTone.panel
                // The bar's window is along an edge of its screen: from where the item is in it, where it is on the screen
                screen: item.QsWindow.window?.screen ?? null
                place: {
                    const at = item.mapToItem(null, item.width / 2, item.height / 2), window = item.QsWindow.window;
                    if (!window || !screen) return Qt.point(-1, -1);
                    const along = Place.alongOf(Place.bar, at.x, at.y) - (Place.upright ? height : width) / 2;
                    const spot = Place.box(Place.bar, along, Place.awayOf(Place.bar, at.x, at.y, window.width, window.height) + (Place.upright ? item.width : item.height) / 2 + 6,
                        Place.upright ? height : width, Place.upright ? width : height, screen.width, screen.height);
                    return Qt.point(spot.x, spot.y);
                }
                Counted { id: tooltipText; anchors.centerIn: parent; text: item.told; count: item.count }
            }
        }
    }
}
