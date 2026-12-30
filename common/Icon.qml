import QtQuick
import QtQuick.Shapes
import qs.common.options

// One of the shapes in Icons. A new shape replaces the old one with the spring: the change shows, it does not jump. Of two that
// are the same with something more (mute, offline), only that comes or goes. The second shape exists only while they cross.
Item {
    id: icon
    property string path: ""
    property color color: Theme.text
    property int size: Theme.iconSize
    property real trim: 0   // empty grid units to cut from each side, for narrow shapes

    width: size * (24 - 2 * trim) / 24
    // An even height, and no rounding by the anchors: a symbol of 15 or 17 in an even row went half a pixel up in one place
    // and down in another, off the middle of its text. The larger ones are buttons, with no text beside them.
    height: size + size % 2
    implicitWidth: width
    implicitHeight: size + size % 2
    anchors.alignWhenCentered: false
    readonly property real drop: (height - size) / 2 - (size <= Theme.iconSize ? TextLine.rise : 0)

    property string shown: ""
    property string leaving: ""
    property bool ready: false
    Component.onCompleted: { shown = path; ready = true; }
    onPathChanged: {
        if (!ready) return;
        if (path === leaving) {   // back before the end: from where it is
            leaving = shown;
            shown = path;
            further = -further;
            const at = cross.value, speed = cross.velocity;
            cross.value = 1 - at;
            cross.velocity = -speed;
            cross.start();
            return;
        }
        further = Accessibility.reduceMotion ? 0 : Icons.further(shown, path);
        leaving = shown;
        shown = path;
        cross.target = 0;
        cross.snap();
        cross.target = 1;
    }
    Spring { id: cross; target: 1; onValueChanged: if (value >= 1) icon.leaving = "" }

    // Between two of a kind, both are drawn in the same place, and an edge goes over them: on one side of it is the one with more, on
    // the other the one with less. It goes along the line that strikes a symbol out, else from left to right.
    property int further: 0
    readonly property bool sweeps: further !== 0 && leaving !== ""
    readonly property bool strikes: Icons.struck.includes(shown) || Icons.struck.includes(leaving)
    readonly property real edge: further > 0 ? cross.value : 1 - cross.value
    readonly property real beside: sweeps ? Icons.shift(leaving) + (Icons.shift(shown) - Icons.shift(leaving)) * cross.value : 0   // where both are, on the grid

    // As Apple's symbols do: the old one shrinks away first, the new one grows in from half its size.
    Glyph {
        path: icon.shown
        part: icon.sweeps ? icon.further : 0
        strength: icon.sweeps ? 1 : Math.max(0, Math.min(1, (cross.value - 0.25) / 0.75))
        scale: icon.sweeps ? 1 : 0.5 + 0.5 * cross.still(1)
    }
    Loader {
        active: icon.leaving !== ""
        sourceComponent: Glyph {
            path: icon.leaving
            part: icon.sweeps ? -icon.further : 0
            strength: icon.sweeps ? 1 : Math.max(0, 1 - cross.value / 0.6)
            scale: icon.sweeps ? 1 : Math.max(0, 1 - 0.5 * cross.still(0))
        }
    }

    component Glyph: Shape {
        id: glyph
        property string path: ""
        property real strength: 1
        property int part: 0   // 1: it shows before the edge, -1: after it, 0: all of it
        // A dense symbol is drawn smaller in the middle of the same box.
        readonly property real drawn: Icons.dense.includes(path) ? icon.size * Theme.denseIconSize / Theme.iconSize : icon.size
        readonly property real inset: (icon.size - drawn) / 2

        width: icon.size
        height: icon.size   // explicit: Shape derives its implicit size from the path
        preferredRendererType: Shape.CurveRenderer
        transform: Translate { x: (-icon.trim + (glyph.part !== 0 ? icon.beside - Icons.shift(glyph.path) : 0)) * icon.size / 24 + glyph.inset; y: glyph.inset + icon.drop }

        ShapePath {
            fillColor: glyph.ink
            fillGradient: glyph.part !== 0 ? sweep : null
            fillRule: ShapePath.WindingFill
            strokeWidth: -1
            scale: Qt.size(glyph.drawn / 24, glyph.drawn / 24)
            PathSvg { path: glyph.path }
        }
        readonly property color ink: Qt.rgba(icon.color.r, icon.color.g, icon.color.b, icon.color.a * strength)
        LinearGradient {
            id: sweep
            readonly property real soft: 0.12   // the edge, as a part of the way
            readonly property real first: !icon.strikes && Icons.kin[0].includes(glyph.path) ? 0.5 : 0   // the waves are past the middle: no wait for the speaker
            readonly property real from: (first + icon.edge * (1 + soft - first) - soft) * glyph.drawn
            x1: from; y1: icon.strikes ? from : 0
            x2: from + soft * glyph.drawn; y2: icon.strikes ? x2 : 0
            GradientStop { position: 0; color: glyph.part > 0 ? glyph.ink : Qt.alpha(glyph.ink, 0) }
            GradientStop { position: 1; color: glyph.part > 0 ? Qt.alpha(glyph.ink, 0) : glyph.ink }
        }
    }
}
