import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// What stays on or off, as a symbol in a disc: light when on. In a group (Segments) the disc shows only then.
Item {
    id: disc
    property string icon: ""
    property string text: ""
    property bool on: false
    property bool bare: false      // no disc while off
    property real seat: 0          // in a group: how much its disc shows while off
    property bool action: false    // does something once
    property bool turned: false    // what it unfolds is open
    property int size: 32
    property real wide: size       // joined to the bar it is a button of another shape (Segments)
    property real tall: size
    property real round: size / 2
    property bool holds: false     // holding it does something else
    signal chosen()
    signal held()

    property bool picked: false
    readonly property bool takesKeys: true
    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
    function press() { if (action) Cove.tap(); else Cove.toggle(!on); tip.hover(false); chosen(); }
    onPointedChanged: tip.hover(pointed)

    readonly property real glow: Math.max(0, Math.min(1, lit.value))
    function between(a, b) { return Qt.rgba(a.r + (b.r - a.r) * glow, a.g + (b.g - a.g) * glow, a.b + (b.b - a.b) * glow, a.a + (b.a - a.a) * glow); }
    opacity: enabled ? 1 : 0.4
    Spring { id: lit; target: disc.on ? 1 : 0 }
    QuickSpring { id: hover; atOnce: disc.bare; quick: !disc.bare; target: disc.pointed || disc.turned ? 1 : 0 }

    Rectangle {
        anchors.centerIn: parent
        width: disc.wide; height: disc.tall; radius: disc.round
        color: disc.between(Theme.highlight, Theme.settingsAccent())
        border { width: disc.picked && !disc.bare ? 2 : 0; color: Theme.text }
        opacity: disc.bare ? Math.max(disc.glow, disc.seat) : 1
        scale: 1 + 0.05 * hover.value * (disc.bare ? disc.glow : 1)
    }
    SelectionBox {   // round, as what lights up
        visible: disc.bare
        anchors.centerIn: parent
        width: disc.wide; height: disc.tall; radius: disc.round
        opacity: hover.value * (1 - disc.glow)
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: Theme.iconSize; symbol: disc.icon }
    Icon {
        anchors.centerIn: parent
        path: disc.icon
        color: disc.between(Theme.text, Theme.inverse)
        scale: push.factor
        opacity: push.shade
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: disc.press(); onPressAndHold: e => { if (disc.holds) disc.held(); else e.accepted = false; } }
    Tip { id: tip; item: disc; text: disc.text }
}
