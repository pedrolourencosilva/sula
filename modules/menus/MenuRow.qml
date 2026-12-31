import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// A line of a menu to click: icon (optional), text, a short status and an arrow.
Item {
    id: row

    property string text: ""
    property string status: ""
    property string icon: ""         // a path from Icons
    property string iconSource: ""   // or an app's icon
    property Component lead: null    // or something else in its place
    property string mark: ""         // an icon at the end
    property Component trail: null   // or something else at the end
    property string question: ""     // takes the place of the text while `asking`
    property bool asking: false
    property var inUse: null         // in a list to choose from: whether it is the one chosen, with a tick
    property color color: inUse === false ? Theme.dimmed : Theme.text
    property int weight: inUse ? Theme.strongWeight : Theme.normalWeight
    readonly property color ink: BarTone.raise(color, highlight.value)       // under the pointer
    readonly property color dimmedInk: BarTone.lit(highlight.value)
    property bool arrow: false
    property bool turned: false
    property bool active: false   // its right-click menu is open
    property bool more: false     // it has one: "more" says so under the pointer, in the place of what is at the end
    property bool clickable: enabled   // only then it lights up under the pointer

    property real starts: 0   // where the line itself starts, after a button of its own (BackButton): its box too

    property bool tapSound: true   // off for switches and rows with only a right-click action

    property bool closes: false   // choosing it closes the menu, or folds the list it is in: it blinks first
    Blink {
        id: blink
        onDone: {
            if (Menus.choosing !== row) return;
            Menus.choosing = null;
            row.chosen();
        }
    }

    signal chosen()
    signal rightClicked(real x, real y)

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: clickable
    readonly property bool pointed: hover.inside && !Menus.keyed || picked
    property point at   // where it was pressed
    function press(x = Theme.menuIndent, y = height) {
        if (!clickable || Menus.choosing) return;
        at = Qt.point(x, y);
        if (tapSound) Cove.tap();
        if (!closes) { chosen(); return; }
        Menus.choosing = row;
        blink.begin();
    }
    function offer() {
        if (more) rightClicked(dots.x + dots.width / 2, height);   // against the button
        else rightClicked(Theme.menuIndent, height);
    }

    Layout.fillWidth: true
    implicitHeight: Theme.menuRowHeight

    HoverHandler {
        id: hover
        margin: 8   // at the sides; over and under it is another line, where a click would miss this one
        readonly property bool inside: hovered && point.position.y >= 0 && point.position.y < row.height && (row.starts === 0 || point.position.x >= row.starts)
    }
    SelectionBox {
        id: pressHighlight
        anchors { fill: parent; leftMargin: row.starts - 8; rightMargin: -8 }
        radius: 7
        opacity: highlight.value * push.shade
        transform: Scale {
            origin.y: pressHighlight.height / 2
            yScale: push.factor
        }
        PressSpring { id: push; held: mouse.pressed && row.clickable && !row.closes; heldScale: Theme.menuPressScale }
        QuickSpring { id: highlight; atOnce: true; target: blink.lights(row.pointed && row.clickable || row.active) ? 1 : 0 }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) { row.rightClicked(e.x - 8, e.y); return; }
            row.press(e.x - 8, e.y);
        }
    }

    RowLayout {
        anchors { fill: parent; rightMargin: 2 }
        spacing: 10

        Loader {
            active: row.icon !== ""
            visible: active
            Layout.preferredWidth: Theme.iconSize
            sourceComponent: Icon { path: row.icon; color: row.ink }
        }
        Loader {
            active: row.iconSource !== ""
            visible: active
            sourceComponent: AppIcon { implicitSize: 16; source: row.iconSource; opacity: row.enabled ? 1 : 0.4 }
        }
        Loader {
            active: row.lead !== null
            visible: active
            sourceComponent: row.lead
        }
        Label {
            id: words
            text: row.text
            color: row.ink
            font.weight: row.weight
            opacity: 1 - question.opacity
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.rightMargin: row.more && row.status === "" && row.trail === null ? Theme.iconSize : 0   // where "more" shows
        }
        StatusText {
            text: row.status
            color: row.dimmedInk
            opacity: 1 - dots.opacity
            Layout.preferredWidth: implicitWidth
            Layout.maximumWidth: row.width * 0.6
        }
        Loader {
            active: row.mark !== ""
            visible: active
            Layout.preferredWidth: Theme.iconSize
            sourceComponent: Icon { path: row.mark; color: row.ink }
        }
        Loader {   // the others keep its place, so that what is before it stays in line
            active: row.inUse !== null
            visible: active
            sourceComponent: Tick { on: row.inUse === true; color: row.ink }
        }
        Loader {
            active: row.trail !== null
            visible: active
            opacity: 1 - dots.opacity
            sourceComponent: row.trail
        }
        Label {
            id: arrow
            visible: row.arrow
            text: "›"
            color: row.dimmedInk
            rotation: turn.value
            MenuSpring { id: turn; moves: true; target: row.turned ? 90 : 0 }
        }
    }
    MoreButton {
        id: dots
        anchors { right: parent.right; rightMargin: 2 + (row.arrow ? arrow.implicitWidth + 10 : 0); verticalCenter: parent.verticalCenter }
        shown: row.more && (row.pointed || row.active)
        onClicked: row.offer()
    }
    Label {
        id: question
        visible: opacity > 0.01
        x: words.x
        width: words.width
        height: parent.height
        text: row.question
        color: row.ink
        elide: Text.ElideRight
        opacity: Math.max(0, Math.min(1, asked.value))
        Spring { id: asked; target: row.asking ? 1 : 0 }
    }
}
