import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.common
import qs.common.state
import qs.pieces
import qs.services
import "../../common/state/search.js" as Find

// The windows of the app under the pointer, in small, in the box of its name (DockName): a click goes to one, the cross closes it. In a
// row or, with the dock at a side, in a column, in the order of the parts of its mark. Each is a still picture (WindowPicture),
// taken as this opens.
Item {
    id: peek
    required property var dock
    required property string app
    required property bool on       // up, and not on its way out
    required property real room     // for all of them, along the dock
    signal picked

    readonly property int frame: Theme.previewFrame
    readonly property int header: Theme.menuRowHeight
    // As many as its menu, and no more than can be told apart
    readonly property int most: Math.max(2, Math.min(10, Math.floor((room - 2 * frame) / (2 * frame + (dock.upright ? header + Theme.previewLeast / 2 : Theme.previewLeast)))))
    readonly property var windows: {
        const own = Dock.windows(app);
        if (own.length <= most) return own;
        const last = Launch.windowsOf(app).slice(0, most);
        return own.filter(window => last.includes(window));
    }
    // The cross is there once no picture is on its way: one asked for as its window closes ends the shell (Captures)
    readonly property bool still: { for (let i = 0; i < cards.count; i++) if (cards.itemAt(i)?.asking) return false; return true; }

    // Where each one goes: all as large as there is room for, at most half of the chosen one in the switcher
    readonly property var places: {
        const upright = dock.upright, sizes = [];
        for (let i = 0; i < cards.count; i++) {
            const full = cards.itemAt(i)?.full ?? Qt.size(16, 10);
            const fit = Math.min(1, Theme.previewWidth / 2 / full.width, Theme.previewHeight / 2 / full.height);
            sizes.push(Qt.size(full.width * fit, full.height * fit));
        }
        const around = 2 * frame + (upright ? header : 0), free = room - 2 * frame - sizes.length * around;
        const total = sizes.reduce((sum, size) => sum + (upright ? size.height : Math.max(Theme.previewLeast, size.width)), 0);
        const part = Math.min(1, free / Math.max(1, total)), found = [];
        const cells = sizes.map(size => Qt.size(Math.round(Math.max(Theme.previewLeast * (upright ? 1 : part), size.width * part)) + 2 * frame, Math.round(size.height * part) + 2 * frame + header));
        const across = Math.max(0, ...cells.map(cell => upright ? cell.width : cell.height));
        let at = frame;
        for (const cell of cells) {   // as deep as the deepest, for the names to be in line
            found.push(upright ? Qt.rect(frame, at, across, cell.height) : Qt.rect(at, frame, cell.width, across));
            at += upright ? cell.height : cell.width;
        }
        return { cards: found, part: part, width: upright ? across + 2 * frame : at + frame, height: upright ? at + frame : across + 2 * frame };
    }
    width: places.width
    height: places.height

    Repeater {
        id: cards
        model: ScriptModel { values: peek.windows }
        Item {
            id: card
            required property var modelData
            required property int index
            readonly property var place: peek.places.cards[index] ?? Qt.rect(0, 0, 1, 1)
            readonly property var about: Hyprland.toplevels.values.find(w => w.wayland === modelData) ?? null
            readonly property alias full: picture.full
            readonly property alias asking: picture.asking
            readonly property bool pointed: hover.hovered && peek.on
            property bool settled: false   // those that are left move over when one closes; a new one is in its place at once
            Component.onCompleted: Qt.callLater(() => settled = true)
            MenuSpring { id: left; moves: true; target: card.place.x; onTargetChanged: if (!card.settled) snap() }
            MenuSpring { id: top; moves: true; target: card.place.y; onTargetChanged: if (!card.settled) snap() }
            x: left.value
            y: top.value
            width: place.width
            height: place.height

            Rectangle {
                anchors.fill: parent
                radius: Theme.menuRadius - peek.frame
                color: Theme.highlight
                visible: card.pointed
            }
            Label {
                anchors { left: parent.left; right: cross.left; leftMargin: peek.frame; rightMargin: peek.frame }
                height: peek.header
                y: peek.frame / 2
                elide: Text.ElideRight
                color: card.pointed || card.modelData.activated ? Theme.text : Theme.dimmed
                text: { const name = Dock.name(peek.app); return Find.shortTitle(card.modelData.title, name) || name; }
            }
            MouseArea {
                anchors.fill: parent
                enabled: peek.on
                onClicked: { Cove.tap(); peek.picked(); Dock.go(card.modelData); }
            }
            MouseArea { anchors { fill: cross; margins: -6 } }   // a click there never goes to the window, with the cross still to come
            CloseButton {
                id: cross
                anchors { right: parent.right; rightMargin: peek.frame }
                y: peek.frame / 2 + (peek.header - height) / 2
                shown: card.pointed && peek.still
                onClicked: { Cove.tap(); Captures.leave(); card.modelData.close(); }
            }
            ClippingRectangle {
                id: box
                readonly property real fit: Math.min(1, Theme.previewWidth / 2 / card.full.width, Theme.previewHeight / 2 / card.full.height) * peek.places.part
                x: Math.round((parent.width - width) / 2)
                y: peek.frame + peek.header + Math.round((parent.height - 2 * peek.frame - peek.header - height) / 2)
                width: Math.max(1, Math.round(card.full.width * fit))
                height: Math.max(1, Math.round(card.full.height * fit))
                radius: Theme.menuRadius - 2 * peek.frame
                color: picture.taken ? "transparent" : Theme.highlight
                Icon { anchors.centerIn: parent; path: Icons.apps; size: icon.width; color: Theme.dimmed; visible: icon.visible && icon.source.toString() === "" }
                AppIcon {   // no picture came
                    id: icon
                    anchors.centerIn: parent
                    width: Math.min(Theme.dockIcon, parent.height / 2)
                    height: width
                    visible: late.done && !picture.taken
                    source: Dock.icon(peek.app)
                }
                Timer { id: late; property bool done: false; interval: 200; running: true; onTriggered: done = true }
                WindowPicture {
                    id: picture
                    anchors.fill: parent
                    address: card.about?.address ?? ""
                    size: { const size = card.about?.lastIpcObject?.size; return size ? Qt.size(size[0], size[1]) : Qt.size(0, 0); }
                    on: peek.on
                    settle: Theme.previewWait
                }
            }
            Rectangle {   // a dark window on a dark glass
                anchors.fill: box
                radius: box.radius
                color: "transparent"
                border { width: 1; color: Theme.outline }
            }
            HoverHandler { id: hover }
        }
    }
}
