import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// A question that comes out of a button with only a symbol, over the menu it is in, with both answers and neither standing out
// (as in the screenshot editor). `item` is the button; `origin` where the window of the menu is on the screen.
PopupGlass {
    id: balloon
    required property Item item
    property bool open: false
    property string text: ""
    property string yes: ""
    property point origin
    signal answered(bool agreed)

    readonly property real shown: Math.max(0, Math.min(1, out.value))   // what is under it goes with this: clear glass would show it through the words
    readonly property int gap: 8
    readonly property Item tiles: item.parent   // in a column of the menu
    readonly property real middle: tiles.parent.x + tiles.x + item.x + item.width / 2
    readonly property point corner: { x; y; origin; return parent.mapToItem(null, x, y); }
    screen: item.QsWindow?.window?.screen ?? null
    place: Qt.point(origin.x + corner.x, origin.y + corner.y)
    z: 1
    visible: open || out.value > 0
    enabled: open
    radius: Theme.menuRadius
    width: inner.implicitWidth + 2 * Theme.contextPadding
    height: inner.implicitHeight + 2 * Theme.contextPadding
    x: Math.round(Math.max(Theme.contextPadding, Math.min(parent.width - width - Theme.contextPadding, middle - width / 2)))
    y: Math.round(tiles.parent.y + tiles.y + item.y - gap - height)
    opacity: Math.max(0.0015, shown)
    transform: Scale {
        origin { x: balloon.middle - balloon.x; y: balloon.height + balloon.gap }
        xScale: 0.7 + 0.3 * out.still(1)   // as the right click menus
        yScale: xScale
    }
    Spring { id: out; target: balloon.open && balloon.ready ? 1 : 0 }
    MouseArea { anchors.fill: parent; hoverEnabled: true }

    Column {
        id: inner
        x: Theme.contextPadding
        y: Theme.contextPadding
        spacing: Theme.contextPadding
        Label {
            width: answers.width
            height: Theme.menuRowHeight
            horizontalAlignment: Text.AlignHCenter
            text: balloon.text
            font.weight: Theme.strongWeight
        }
        Row {
            id: answers
            spacing: Theme.contextPadding
            readonly property real each: Math.max(no.least, yes.least)
            Answer { id: no; width: parent.each; text: "Cancel"; onChosen: { Cove.tap(); balloon.answered(false); } }
            Answer { id: yes; width: parent.each; text: balloon.yes; onChosen: balloon.answered(true) }
        }
    }

    component Answer: Rectangle {
        id: answer
        property alias text: words.text
        readonly property real least: words.implicitWidth + 2 * Theme.settingsInset
        signal chosen()
        property bool picked: false   // for the arrows (MenuKeys)
        readonly property bool takesKeys: true
        readonly property bool pointed: touch.containsMouse && !Menus.keyed || picked
        function press() { chosen(); }
        height: Theme.settingsAction
        radius: Theme.menuRadius - Theme.contextPadding
        color: Theme.highlight
        scale: dip.factor
        PressSpring { id: dip; held: touch.pressed; contentSize: answer.width }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.highlight
            opacity: lit.value
            QuickSpring { id: lit; quick: true; target: answer.pointed ? 1 : 0 }
        }
        Label { id: words; anchors.centerIn: parent; font.weight: Theme.strongWeight }
        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; onClicked: answer.press() }
    }
}
