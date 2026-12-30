import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state
import qs.common.options

// A button of the control centre that stays on or off: white when on, or a light tone of the wallpaper with its material. With `detail` it is a large one, with its name and what it is
// connected to; without, only its symbol, and the name comes in a tooltip. With `line` it is a low one, its name beside the symbol, or alone in the middle.
// As `part` it is one of those of a single bar, drawn by who has them.
Item {
    id: tile
    property string icon: ""   // a path from Icons
    property string text: ""
    property string detail: ""
    property bool on: false
    property bool action: false   // does something once: never white
    property bool line: false
    property bool part: false
    property string question: ""  // takes the place of the name of a low one while `asking`
    property bool asking: false
    property bool turned: false   // what it unfolds is open
    property bool silent: false   // what it does has a sound of its own
    signal chosen()

    // Where it is, in cells of the grid it is in (TileGrid)
    property rect cell
    readonly property rect at: parent.place(cell)
    x: at.x; y: at.y; width: at.width; height: at.height

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: true
    readonly property bool pointed: mouse.containsMouse && !Menus.keyed || picked
    function press() { if (!action) Cove.toggle(!on); else if (!silent) Cove.tap(); tip.hover(false); chosen(); }
    onPointedChanged: tip.hover(pointed)

    readonly property bool named: detail !== ""
    readonly property bool tall: cell.height > 1   // the symbol above the names, not beside them
    readonly property int margin: 12

    readonly property real glow: Math.max(0, Math.min(1, lit.value))
    function between(a, b) { return Qt.rgba(a.r + (b.r - a.r) * glow, a.g + (b.g - a.g) * glow, a.b + (b.b - a.b) * glow, a.a + (b.a - a.a) * glow); }
    readonly property color ink: between(Theme.text, Theme.inverse)
    // On the wallpaper's tone, less light than white, the small text is stronger, to keep 4.5:1
    readonly property real quiet: Theme.settingsTinted() ? (Theme.dimmed.a + Theme.text.a) / 2 : Theme.dimmed.a
    readonly property HangGlass pane: part || Theme.strong ? null : parent.pane ?? null
    readonly property bool glassy: pane !== null && pane.loaded > 0
    // Off, on the lit glass: stronger than on the menu, which is darker
    readonly property color quietInk: between(glassy && !Theme.lightGlass ? Theme.text : Theme.dimmed, Qt.alpha(Theme.inverse, quiet))

    opacity: enabled ? 1 : 0.4

    Spring { id: lit; target: tile.on ? 1 : 0 }
    QuickSpring { id: hover; quick: true; target: tile.pointed || tile.turned ? 1 : 0 }

    Rectangle {   // with no liquid glass there are no pictures to draw with
        anchors.fill: parent
        visible: !tile.part && !tile.glassy
        radius: Theme.controlTileRadius
        color: tile.line ? Theme.controlBar : Theme.highlight
        border { width: Theme.strong ? 1 : 0; color: Theme.outline }
    }
    TileGlass {
        anchors.fill: parent
        visible: tile.glassy && tile.glow < 1   // covered once it is on
        pane: tile.pane
        sheet: tile.parent.sheet
        place: Qt.point(tile.parent.origin.x + tile.x, tile.parent.origin.y + tile.y)
        hot: hover.value * (1 - tile.glow)
    }
    Rectangle {
        anchors { fill: parent; margins: tile.part ? 3 : 0 }
        radius: Theme.controlTileRadius - anchors.margins
        color: Theme.highlight
        visible: !tile.glassy
        opacity: hover.value * (1 - tile.glow)
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.controlTileRadius
        color: Theme.settingsAccent()
        opacity: tile.glow * (1 - 0.1 * hover.value)
    }
    Rectangle {   // picked with the arrows: on a white one the shade hardly shows
        anchors { fill: parent; margins: -3 }
        radius: Theme.controlTileRadius + 3
        color: "transparent"
        border { width: 2; color: Theme.dimmed }
        opacity: ring.value
        visible: opacity > 0.01
        QuickSpring { id: ring; quick: true; target: tile.picked ? 1 : 0 }
    }
    PressSpring { id: push; held: mouse.pressed; contentSize: tile.icon !== "" ? symbol.size : tile.width; symbol: tile.icon }
    Icon {
        id: symbol
        visible: path !== ""
        x: tile.named || tile.line ? tile.margin : (parent.width - width) / 2
        y: tile.tall ? tile.margin : (parent.height - height) / 2
        size: tile.tall ? Theme.largeIconSize : Theme.iconSize
        path: tile.icon
        color: tile.ink
        scale: push.factor
        opacity: push.shade
    }
    Column {
        id: names
        visible: tile.named
        x: tile.tall ? tile.margin : symbol.x + symbol.width + 8
        y: tile.tall ? parent.height - height - tile.margin + 2 : Math.round((parent.height - height) / 2)
        width: parent.width - x - 9
        Label { width: parent.width; elide: Text.ElideRight; text: tile.text; color: tile.ink; font.weight: Theme.strongWeight }
        FadeText { id: link; width: parent.width; text: tile.detail; color: tile.quietInk }
    }
    Loader {
        active: tile.line
        x: tile.icon !== "" ? symbol.x + symbol.width + 10 : 9
        scale: tile.icon !== "" ? 1 : push.factor
        opacity: tile.icon !== "" ? 1 : push.shade
        width: parent.width - x - 9
        height: parent.height
        sourceComponent: Item {
            Label { anchors.fill: parent; horizontalAlignment: tile.icon !== "" ? Text.AlignLeft : Text.AlignHCenter; elide: Text.ElideRight; text: tile.text; opacity: 1 - question.opacity }
            Label { id: question; anchors.fill: parent; elide: Text.ElideRight; text: tile.question; opacity: Math.max(0, Math.min(1, asked.value)) }
            Spring { id: asked; target: tile.asking ? 1 : 0 }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: tile.press()
    }
    Tip { id: tip; item: tile; text: tile.line ? "" : !tile.named ? tile.text : link.truncated ? tile.detail : "" }
}
