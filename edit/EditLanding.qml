import QtQuick
import qs.common

// Where the widget in the hand would go when let go (EditDesktop.landing): its place alone, or the plate it would make.
Item {
    id: aim
    required property var desk   // the EditDesktop it is on

    Rectangle {   // where what is held would go, alone
        id: outline
        readonly property var to: desk.landing && !desk.landing.union ? desk.landing.rect : null
        property rect last
        onToChanged: if (to) {
            last = to;
            if (seen.value < 0.01) { goX.snap(); goY.snap(); }
        }
        Spring { id: goX; moves: true; target: outline.last.x }
        Spring { id: goY; moves: true; target: outline.last.y }
        Spring { id: seen; target: outline.to ? 1 : 0 }
        x: goX.value
        y: goY.value
        width: last.width
        height: last.height
        radius: Theme.menuRadius
        color: Theme.highlight
        border { width: 1 / desk.size; color: Theme.dimmed }
        opacity: seen.value
        visible: opacity > 0
    }
    Rectangle {   // what it would make, joined: grows out of the plate that is there, under what is held
        id: union
        readonly property var to: desk.landing?.union ?? null
        property rect last
        onToChanged: if (to) {
            const from = desk.landing.beside;
            if (lit.value < 0.01) for (const [spring, at] of [[unionX, from.x], [unionY, from.y], [unionW, from.width], [unionH, from.height]]) {
                spring.snap();
                spring.value = at;
            }
            last = to;
            for (const spring of [unionX, unionY, unionW, unionH]) spring.start();
        }
        Spring { id: unionX; moves: true; target: union.last.x }
        Spring { id: unionY; moves: true; target: union.last.y }
        Spring { id: unionW; moves: true; target: union.last.width }
        Spring { id: unionH; moves: true; target: union.last.height }
        Spring { id: lit; target: union.to ? 1 : 0 }
        x: unionX.value
        y: unionY.value
        width: unionW.value
        height: unionH.value
        radius: Theme.menuRadius
        color: "transparent"
        border { width: 2 / desk.size; color: desk.mark }
        opacity: Math.max(0, Math.min(1, lit.value))
        visible: opacity > 0
    }
}
