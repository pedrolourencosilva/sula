import QtQuick
import QtQuick.Shapes

// One of the shapes in Icons. A new shape replaces the old one with the spring (mute, pause,
// offline): the change shows, it does not jump. The second shape exists only while they cross.
Item {
    id: icon
    property string path: ""
    property color color: Ink.of(this).text
    property int size: Theme.iconSize
    property real trim: 0   // empty grid units to cut from each side, for narrow shapes

    width: size * (24 - 2 * trim) / 24
    height: size

    property string shown: ""
    property string leaving: ""
    property bool ready: false
    Component.onCompleted: { shown = path; ready = true; }
    onPathChanged: {
        if (!ready) return;
        leaving = shown;
        shown = path;
        cross.target = 0;
        cross.snap();
        cross.target = 1;
    }
    Spring { id: cross; target: 1; onValueChanged: if (value >= 1) icon.leaving = "" }

    // As Apple's symbols do: the old one shrinks away first, the new one grows in from half its size.
    Glyph {
        path: icon.shown
        strength: Math.max(0, Math.min(1, (cross.value - 0.25) / 0.75))
        scale: 0.5 + 0.5 * cross.value
    }
    Loader {
        active: icon.leaving !== ""
        sourceComponent: Glyph {
            path: icon.leaving
            strength: Math.max(0, 1 - cross.value / 0.6)
            scale: Math.max(0, 1 - 0.5 * cross.value)
        }
    }

    component Glyph: Shape {
        id: glyph
        property string path: ""
        property real strength: 1
        // A dense symbol is drawn smaller in the middle of the same box.
        readonly property real drawn: Icons.dense.includes(path) ? icon.size * Theme.denseIconSize / Theme.iconSize : icon.size
        readonly property real inset: (icon.size - drawn) / 2

        width: icon.size
        height: icon.size   // explicit: Shape derives its implicit size from the path
        preferredRendererType: Shape.CurveRenderer
        transform: Translate { x: -icon.trim * icon.size / 24 + glyph.inset; y: glyph.inset }

        ShapePath {
            fillColor: Qt.rgba(icon.color.r, icon.color.g, icon.color.b, icon.color.a * glyph.strength)
            fillRule: ShapePath.WindingFill
            strokeWidth: -1
            scale: Qt.size(glyph.drawn / 24, glyph.drawn / 24)
            PathSvg { path: glyph.path }
        }
    }
}
