import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.common

// One thing drawn on a screenshot, in the image's pixels: { kind, ink, points, area, text }.
Item {
    id: mark
    required property var what
    required property Item picture   // the image, for the blur
    required property real ratio     // pixels to a point
    readonly property real stroke: Theme.shotStroke * ratio
    readonly property var points: what?.points ?? []

    Loader {
        active: ["arrow", "box", "pen"].includes(mark.what?.kind)
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: mark.what.ink
                strokeWidth: mark.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: mark.path() }
            }
        }
    }
    Loader {
        active: mark.what?.kind === "text"
        x: mark.points[0]?.x ?? 0
        y: mark.points[0]?.y ?? 0
        sourceComponent: Label {
            text: mark.what.text
            color: mark.what.ink
            font.pixelSize: Theme.shotText * mark.ratio
            font.weight: Theme.strongWeight
        }
    }
    // Made of so few points that what was there is gone, and then blurred. Blur alone can sometimes be undone.
    Loader {
        readonly property rect area: mark.what?.area ?? Qt.rect(0, 0, 0, 0)
        active: mark.what?.kind === "blur" && area.width >= 1 && area.height >= 1
        x: area.x; y: area.y
        width: area.width; height: area.height
        sourceComponent: Item {
            id: spot
            readonly property real cell: Math.max(10 * mark.ratio, Math.min(width, height) / 5)
            clip: true
            ShaderEffectSource {
                id: few
                anchors.fill: parent
                sourceItem: mark.picture
                sourceRect: Qt.rect(spot.parent.x, spot.parent.y, spot.width, spot.height)
                textureSize: Qt.size(Math.max(2, Math.round(spot.width / spot.cell)), Math.max(2, Math.round(spot.height / spot.cell)))
                smooth: true
            }
            MultiEffect {
                anchors.fill: parent
                source: few
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 24
            }
        }
    }

    function path() {
        const p = points, n = number => Math.round(number * 10) / 10;
        if (p.length < 2) return "";
        const a = p[0], b = p[p.length - 1];
        if (what.kind === "box") {
            const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y), w = Math.abs(b.x - a.x), h = Math.abs(b.y - a.y);
            const r = Math.min(2 * stroke, w / 2, h / 2);
            return `M${n(x + r)} ${n(y)}h${n(w - 2 * r)}a${n(r)} ${n(r)} 0 0 1 ${n(r)} ${n(r)}v${n(h - 2 * r)}a${n(r)} ${n(r)} 0 0 1 ${n(-r)} ${n(r)}`
                + `h${n(2 * r - w)}a${n(r)} ${n(r)} 0 0 1 ${n(-r)} ${n(-r)}v${n(2 * r - h)}a${n(r)} ${n(r)} 0 0 1 ${n(r)} ${n(-r)}z`;
        }
        if (what.kind === "arrow") {
            const long = Math.hypot(b.x - a.x, b.y - a.y), turn = Math.atan2(b.y - a.y, b.x - a.x);
            const head = Math.min(5 * stroke, long / 2), wing = side => n(b.x - head * Math.cos(turn + side)) + " " + n(b.y - head * Math.sin(turn + side));
            return `M${n(a.x)} ${n(a.y)}L${n(b.x)} ${n(b.y)}M${wing(0.55)}L${n(b.x)} ${n(b.y)}L${wing(-0.55)}`;
        }
        let line = `M${n(a.x)} ${n(a.y)}`;   // the pen: through the middle of each step, so that it has no corners
        for (let i = 1; i < p.length - 1; i++) line += `Q${n(p[i].x)} ${n(p[i].y)} ${n((p[i].x + p[i + 1].x) / 2)} ${n((p[i].y + p[i + 1].y) / 2)}`;
        return line + `L${n(b.x)} ${n(b.y)}`;
    }
}
