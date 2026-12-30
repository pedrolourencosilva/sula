import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Draws on a screenshot (common/state/Sketch.qml) where it was taken, at its real size: the screen dims, the image goes back to
// its place and the tools come under it. Nothing exists while closed.
Scope {
    id: editor
    property bool showing: false   // until it has faded
    Binding { target: Shot; property: "dimmed"; value: editor.showing }
    Connections { target: Sketch; function onOpenChanged() { if (Sketch.open) editor.showing = true; } }

    LazyLoader {
        active: (Sketch.open || editor.showing) && Shot.backed
        PanelWindow {
            id: win
            screen: Shot.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-shot-edit"
            WlrLayershell.keyboardFocus: Sketch.open && ready ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: Sketch.open ? hand : null }

            property bool ready: false   // the image is drawn: it can leave the corner
            readonly property bool open: Sketch.open && ready
            readonly property rect region: Shot.region
            readonly property real ratio: base.sourceSize.width > 0 ? base.sourceSize.width / region.width : 1   // pixels to a point
            readonly property rect crop: hand.cutting ?? Sketch.crop
            property bool handed: false   // its small copy is on its way to the corner

            Connections {
                target: base.Window.window
                enabled: !win.ready && base.status === Image.Ready && plate.ready
                function onFrameSwapped() { win.ready = true; Shot.editorReady(); }
            }
            Connections { target: Shot; function onAloftChanged() { if (Shot.aloft && !Sketch.open) win.handed = true; } }
            Spring { id: reveal; target: win.open ? 1 : 0; onValueChanged: win.check() }
            Spring { id: way; moves: true; target: win.open || !Sketch.open ? 1 : 0 }   // from the corner to its place
            onHandedChanged: check()
            function check() { if (!Sketch.open && reveal.value < 0.005 && (handed || !Shot.here)) editor.showing = false; }
            Connections { target: Shot; function onHereChanged() { win.check(); } }

            Rectangle { anchors.fill: parent; color: Theme.background; opacity: reveal.value }

            Item {   // the image and what is on it, from where it was to its place
                id: stage
                readonly property rect from: Shot.origin
                readonly property real at: way.value
                x: from.x + (win.region.x - from.x) * at
                y: from.y + (win.region.y - from.y) * at
                scale: (from.width + (win.region.width - from.width) * at) / Math.max(1, Sketch.size.width)
                transformOrigin: Item.TopLeft
                visible: win.ready && !win.handed

                Item {   // what a crop leaves out, while it is being chosen
                    id: rest
                    width: Sketch.size.width
                    height: Sketch.size.height
                    visible: opacity > 0.005
                    opacity: cropping.value
                    Spring { id: cropping; target: Sketch.tool === "crop" && Sketch.open ? 1 : 0 }
                    ShaderEffectSource { anchors.fill: parent; sourceItem: rest.visible ? base : null }
                    Rectangle { anchors.fill: parent; color: Theme.background }
                }
                Item {
                    id: sheet   // what is saved: the page, and a pixel or two more
                    x: win.crop.x
                    y: win.crop.y
                    Item {
                        id: page
                        width: win.crop.width
                        height: win.crop.height
                        clip: true
                        Item {
                            x: -win.crop.x
                            y: -win.crop.y
                            Image {
                                id: base
                                source: Shot.url
                                asynchronous: true
                                cache: false
                                mipmap: true   // for the blur, which reads it small
                                onStatusChanged: {
                                    if (status === Image.Ready) Sketch.size = sourceSize;
                                    else if (status === Image.Error) { Shot.say("edit"); Sketch.cancel(); }
                                }
                            }
                            Repeater {
                                model: ScriptModel { values: Sketch.marks }
                                ShotMark { required property var modelData; what: modelData; picture: base; ratio: win.ratio }
                            }
                            ShotMark { what: hand.draft; picture: base; ratio: win.ratio }
                            TextInput {
                                id: words
                                visible: hand.writing
                                color: Sketch.ink
                                selectionColor: Qt.alpha(Sketch.ink, Theme.highlight.a)   // of its own ink: seen on any picture the words are
                                selectedTextColor: color
                                font { family: Theme.fontFamily; pixelSize: Theme.shotText * win.ratio; variableAxes: TextLine.cut(Theme.shotText * win.ratio); weight: Theme.strongWeight; features: ({ "tnum": 1 }) }
                                renderType: Text.CurveRendering
                                cursorDelegate: TextCursor { field: words; tint: Sketch.ink; width: 1.5 * win.ratio }
                                Keys.onEscapePressed: { text = ""; hand.write(); }
                                onAccepted: hand.write()
                            }
                        }
                    }
                }
            }
            Connections {
                target: Sketch
                function onFinish() {
                    hand.write();
                    // Qt multiplies the size by the scale of the screen, which cannot give every number of pixels: the next one
                    // that it can give is taken, and shot-png cuts what is over. So no pixel is ever resized.
                    const scale = win.devicePixelRatio, wide = Math.ceil(page.width / scale), high = Math.ceil(page.height / scale);
                    sheet.width = Math.round(wide * scale);
                    sheet.height = Math.round(high * scale);
                    if (!sheet.grabToImage(result => Sketch.save(result, page.width, page.height), Qt.size(wide, high))) Sketch.save(null);
                }
            }

            Item {   // the edge: the same line as the selection's
                id: frame
                x: stage.x + win.crop.x * stage.scale
                y: stage.y + win.crop.y * stage.scale
                width: win.crop.width * stage.scale
                height: win.crop.height * stage.scale
                visible: stage.visible   // the image leaves without it
                opacity: reveal.value
                Rectangle { anchors { fill: parent; margins: -2 } color: "transparent"; border { width: 1; color: Theme.dark } }
                Rectangle { anchors { fill: parent; margins: -1 } color: "transparent"; border { width: 1; color: Theme.ink(0.92, 1, 0) } }
                Repeater {   // what a crop is pulled by
                    model: 8
                    Rectangle {
                        required property int index
                        readonly property point spot: [Qt.point(0, 0), Qt.point(0.5, 0), Qt.point(1, 0), Qt.point(1, 0.5), Qt.point(1, 1), Qt.point(0.5, 1), Qt.point(0, 1), Qt.point(0, 0.5)][index]
                        x: spot.x * frame.width - width / 2
                        y: spot.y * frame.height - height / 2
                        width: spot.x === 0.5 ? 22 : spot.y === 0.5 ? 6 : 12
                        height: spot.y === 0.5 ? 22 : spot.x === 0.5 ? 6 : 12
                        radius: Math.min(width, height) / 2
                        color: Theme.ink(1, 1, 0)
                        border { width: 1; color: Theme.dark }
                        scale: cropping.still(1)
                        opacity: cropping.value
                    }
                }
            }

            ClickGuard {}
            MouseArea {
                id: hand
                property var draft: null
                property var cutting: null      // the crop while it is pulled
                property bool writing: false
                property point from
                property var pull: null         // which sides follow
                property rect first
                anchors.fill: parent
                enabled: win.open && !Sketch.saving
                hoverEnabled: Sketch.tool === "crop"
                cursorShape: Sketch.tool === "crop" ? shapeAt(mouseX, mouseY) : Sketch.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor

                function pixel(x, y) {
                    const c = Sketch.crop;
                    return Qt.point(Math.max(c.x, Math.min(c.x + c.width, (x - win.region.x) * win.ratio)),
                        Math.max(c.y, Math.min(c.y + c.height, (y - win.region.y) * win.ratio)));
                }
                function sides(x, y) {   // near an edge it pulls that one; inside, all of it moves
                    const l = frame.x, t = frame.y, r = l + frame.width, b = t + frame.height, near = 14;
                    if (x < l - near || x > r + near || y < t - near || y > b + near) return null;
                    const side = { l: Math.abs(x - l) < near, r: Math.abs(x - r) < near, t: Math.abs(y - t) < near, b: Math.abs(y - b) < near };
                    if (side.l && side.r) side.l = x - l < r - x, side.r = !side.l;
                    if (side.t && side.b) side.t = y - t < b - y, side.b = !side.t;
                    side.all = !side.l && !side.r && !side.t && !side.b;
                    return side;
                }
                function shapeAt(x, y) {
                    const s = pull ?? sides(x, y);
                    if (!s) return Qt.ArrowCursor;
                    if (s.all) return Qt.SizeAllCursor;
                    if (s.l && s.t || s.r && s.b) return Qt.SizeFDiagCursor;
                    if (s.r && s.t || s.l && s.b) return Qt.SizeBDiagCursor;
                    return s.l || s.r ? Qt.SizeHorCursor : Qt.SizeVerCursor;
                }
                function write() {   // what was written stays, or nothing if it is empty
                    if (!writing) return;
                    writing = false;
                    const text = words.text.trim();
                    if (text) Sketch.add({ kind: "text", ink: Sketch.ink, points: [Qt.point(words.x, words.y)], text: text });
                    words.text = "";
                    keys.forceActiveFocus();
                }

                onPressed: e => {
                    Sketch.sure = false;
                    if (writing) { write(); return; }
                    from = pixel(e.x, e.y);
                    if (Sketch.tool === "crop") {
                        pull = sides(e.x, e.y);
                        first = Sketch.crop;
                        from = Qt.point(e.x, e.y);
                    } else if (Sketch.tool === "text") {
                        words.text = "";
                        words.x = from.x;
                        words.y = from.y - words.height / 2;
                        writing = true;
                        words.forceActiveFocus();
                    } else draft = { kind: Sketch.tool, ink: Sketch.ink, points: [from] };
                }
                onPositionChanged: e => {
                    if (!pressed) return;
                    if (pull) {
                        const dx = (e.x - from.x) * win.ratio, dy = (e.y - from.y) * win.ratio, least = 16 * win.ratio;
                        let l = first.x, t = first.y, r = l + first.width, b = t + first.height;
                        const w = Sketch.size.width, h = Sketch.size.height;
                        if (pull.all) {
                            l = Math.max(0, Math.min(w - first.width, l + dx)); r = l + first.width;
                            t = Math.max(0, Math.min(h - first.height, t + dy)); b = t + first.height;
                        }
                        if (pull.l) l = Math.max(0, Math.min(r - least, l + dx));
                        if (pull.r) r = Math.min(w, Math.max(l + least, r + dx));
                        if (pull.t) t = Math.max(0, Math.min(b - least, t + dy));
                        if (pull.b) b = Math.min(h, Math.max(t + least, b + dy));
                        l = Math.round(l); t = Math.round(t);
                        cutting = Qt.rect(l, t, Math.round(r) - l, Math.round(b) - t);
                        return;
                    }
                    if (!draft) return;
                    const to = pixel(e.x, e.y);
                    if (draft.kind === "pen") {
                        const last = draft.points[draft.points.length - 1];
                        if (Math.hypot(to.x - last.x, to.y - last.y) < 2 * win.ratio) return;
                        draft = Object.assign({}, draft, { points: [...draft.points, to] });
                    } else if (draft.kind === "blur") {
                        const x = Math.round(Math.min(from.x, to.x)), y = Math.round(Math.min(from.y, to.y));
                        draft = Object.assign({}, draft, { points: [from, to],
                            area: Qt.rect(x, y, Math.round(Math.max(from.x, to.x)) - x, Math.round(Math.max(from.y, to.y)) - y) });
                    } else draft = Object.assign({}, draft, { points: [from, to] });
                }
                onReleased: {
                    if (cutting) Sketch.cut(cutting);
                    cutting = null;
                    pull = null;
                    const made = draft;
                    draft = null;
                    if (!made || made.points.length < 2) return;
                    const a = made.points[0], b = made.points[made.points.length - 1];
                    if (made.kind === "pen" || Math.hypot(b.x - a.x, b.y - a.y) > 4 * win.ratio) Sketch.add(made);
                }
                onCanceled: { draft = null; cutting = null; pull = null; }
            }
            Connections { target: Sketch; function onToolChanged() { hand.write(); } }

            Item {
                id: keys
                focus: true
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier;
                    if (e.key === Qt.Key_Escape) { if (!e.isAutoRepeat) Sketch.leave(); }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Sketch.done();
                    else if (ctrl && e.key === Qt.Key_Z) shift ? Sketch.redo() : Sketch.undo();
                    else if (ctrl && e.key === Qt.Key_Y) Sketch.redo();
                    else return;
                    e.accepted = true;
                }
            }

            PopupGlass {   // the tools: under the image, over it, or in it at the bottom when it takes the whole screen
                id: plate
                readonly property real gap: 12
                readonly property real under: win.region.y + win.region.height + gap
                visible: true   // from the start: its picture of what is behind is slow to come
                screen: win.screen
                place: Qt.point(x, y)
                radius: Theme.menuRadius
                width: tools.implicitWidth + 2 * Theme.contextPadding
                height: Theme.settingsAction + 2 * Theme.contextPadding
                x: Math.round(Math.max(Shot.margin, Math.min(win.width - width - Shot.margin, win.region.x + (win.region.width - width) / 2)))
                y: Math.round(under + height + Shot.margin <= win.height ? under
                    : win.region.y - gap - height >= Shot.margin ? win.region.y - gap - height : win.height - height - Shot.margin)
                opacity: Math.max(0.0015, shown.value)
                transform: Translate { y: (1 - shown.still(1)) * -plate.gap }
                Spring { id: shown; target: win.open && plate.ready ? 1 : 0 }
                MouseArea { anchors.fill: parent }   // a press between the tools draws nothing

                Row {
                    id: tools
                    x: Theme.contextPadding
                    y: Theme.contextPadding
                    spacing: 2
                    enabled: win.open && !Sketch.saving
                    Tool { path: Icons.crop; name: "crop"; label: "Crop" }
                    Gap {}
                    Tool { path: Icons.arrow; name: "arrow"; label: "Arrow" }
                    Tool { path: Icons.box; name: "box"; label: "Box" }
                    Tool { path: Icons.pen; name: "pen"; label: "Pen" }
                    Tool { path: Icons.textTool; name: "text"; label: "Text" }
                    Tool { path: Icons.blur; name: "blur"; label: "Blur" }
                    Gap {}
                    Repeater {
                        model: Theme.shotColors
                        Item {
                            id: swatch
                            required property string modelData
                            readonly property bool chosen: Qt.colorEqual(Sketch.ink, modelData)
                            width: 28
                            height: Theme.settingsAction
                            Rectangle {
                                anchors.centerIn: parent
                                width: 24; height: 24; radius: 12
                                color: "transparent"
                                border { width: 2; color: Theme.text }
                                opacity: ring.value
                                scale: 0.7 + 0.3 * ring.value
                                Spring { id: ring; target: swatch.chosen ? 1 : 0 }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: 16; height: 16; radius: 8
                                color: swatch.modelData
                                // One as dark, or as light, as the plate gets a line that shows
                                readonly property bool lost: Math.abs(color.hslLightness - (Theme.lightGlass ? 1 : 0)) < 0.25
                                border { width: 1; color: lost ? Theme.dimmed : Theme.outline }
                                scale: dip.factor + 0.12 * over.value
                                PressSpring { id: dip; held: dab.pressed; contentSize: 16 }
                                QuickSpring { id: over; quick: true; target: dab.containsMouse && !swatch.chosen ? 1 : 0 }
                            }
                            MouseArea { id: dab; anchors.fill: parent; hoverEnabled: true; onClicked: { Cove.tap(); Sketch.ink = swatch.modelData; } }
                        }
                    }
                    Gap {}
                    Tool { path: Icons.undo; label: "Undo"; usable: Sketch.canUndo; onPicked: Sketch.undo() }
                    Tool { path: Icons.redo; label: "Redo"; usable: Sketch.canRedo; onPicked: Sketch.redo() }
                    Gap {}
                    Tool { id: leaving; path: Icons.close; label: "Cancel"; onPicked: Sketch.leave() }
                    Item { width: 4; height: 1 }
                    Rectangle {
                        id: button
                        width: ok.implicitWidth + 2 * Theme.settingsInset
                        height: Theme.settingsAction
                        radius: Theme.menuRadius - Theme.contextPadding
                        color: Theme.text
                        opacity: Sketch.saving ? 0.6 : 1
                        scale: done.factor
                        PressSpring { id: done; held: finish.pressed; contentSize: button.width }
                        Label { id: ok; anchors.centerIn: parent; text: "Done"; color: Theme.inverse; font.weight: Theme.strongWeight }
                        MouseArea { id: finish; anchors.fill: parent; hoverEnabled: true; onClicked: { Cove.tap(); Sketch.done(); } }
                    }
                }
            }

            PopupGlass {   // the question, out of Cancel: away from the image when there is room
                id: question
                readonly property real gap: 8
                readonly property bool below: plate.y >= plate.under && plate.y + plate.height + gap + height + Shot.margin <= win.height
                readonly property real middle: plate.x + tools.x + leaving.x + leaving.width / 2
                visible: Sketch.sure || ask.value > 0
                screen: win.screen
                place: Qt.point(x, y)
                radius: Theme.menuRadius
                width: inner.implicitWidth + 2 * Theme.contextPadding
                height: inner.implicitHeight + 2 * Theme.contextPadding
                x: Math.round(Math.max(Shot.margin, Math.min(win.width - width - Shot.margin, middle - width / 2)))
                y: Math.round(below ? plate.y + plate.height + gap : plate.y - gap - height)
                opacity: Math.max(0.0015, Math.min(1, ask.value))
                transform: Scale {
                    origin { x: question.middle - question.x; y: question.below ? -question.gap : question.height + question.gap }
                    xScale: 0.7 + 0.3 * ask.still(1)   // as the right click menus
                    yScale: xScale
                }
                Spring { id: ask; target: Sketch.sure && win.open && question.ready ? 1 : 0 }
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
                        text: "Discard your changes?"
                        font.weight: Theme.strongWeight
                    }
                    Row {
                        id: answers
                        spacing: Theme.contextPadding
                        readonly property real each: Math.max(keep.least, drop.least)
                        Answer { id: keep; width: parent.each; text: "Keep editing"; onChosen: Sketch.sure = false }
                        Answer { id: drop; width: parent.each; text: "Discard"; onChosen: Sketch.leave() }
                    }
                }
            }
        }
    }

    component Answer: Rectangle {
        id: answer
        property alias text: words.text
        readonly property real least: words.implicitWidth + 2 * Theme.settingsInset
        signal chosen()
        height: Theme.settingsAction
        radius: Theme.menuRadius - Theme.contextPadding
        color: Theme.highlight
        scale: dip.factor
        PressSpring { id: dip; held: touch.pressed; contentSize: answer.width }
        Label { id: words; anchors.centerIn: parent; font.weight: Theme.strongWeight }
        MouseArea { id: touch; anchors.fill: parent; enabled: Sketch.sure; hoverEnabled: true; onClicked: { Cove.tap(); answer.chosen(); } }
    }
    component Gap: Item {
        width: 13
        height: Theme.settingsAction
        Rectangle { anchors.centerIn: parent; width: 1; height: 18; color: Theme.outline }
    }
    component Tool: Item {
        id: tool
        property string path: ""
        property string name: ""   // of the ones that stay chosen
        property string label: ""
        property bool usable: true
        readonly property bool chosen: name !== "" && Sketch.tool === name
        signal picked()
        width: Theme.settingsAction
        height: Theme.settingsAction
        Rectangle {
            anchors.fill: parent
            radius: Theme.menuRadius - Theme.contextPadding
            color: Theme.highlight
            opacity: glow.value
            QuickSpring { id: glow; quick: true; target: tool.chosen ? 1 : point.containsMouse && tool.usable ? 0.6 : 0 }
        }
        PressSpring { id: push; held: point.pressed && tool.usable; contentSize: Theme.iconSize; symbol: tool.path }
        Icon {
            anchors.centerIn: parent
            scale: push.factor
            path: tool.path
            color: tool.usable ? Theme.text : Theme.disabled
        }
        MouseArea {
            id: point
            anchors.fill: parent
            hoverEnabled: true
            onContainsMouseChanged: tip.hover(containsMouse)
            onPressed: tip.press(null)
            onClicked: {
                tip.hover(false);
                if (!tool.usable) return;
                Cove.tap();
                if (tool.name !== "") Sketch.tool = tool.name;
                tool.picked();
            }
        }
        Tip {   // under the tools, or over them with no room there
            id: tip
            item: tool
            text: tool.label
            gap: 6 + Theme.contextPadding   // from the plate they are on
            side: tool.Window.height - plate.y - plate.height < 50 ? "bottom" : "top"
        }
    }
}
