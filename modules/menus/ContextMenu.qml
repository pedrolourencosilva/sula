import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// A command or a few, offered at the pointer. Opened by a right click. Over them, whose menu it is.
// With the liquid glass it is a thick one (common/thick.frag) over a picture of what is behind, taken
// as it opens and dropped as it closes; else a matte plate in the tone of the menus.
PopupWindow {
    id: menu

    property Item area: null   // what `show` coordinates are relative to
    property point origin      // where its window is on the screen, for the picture of what is behind
    property string text: ""
    property var commands: [text]   // when there is more than one; an empty one is a gap
    property var strip: []          // commands shown side by side at the bottom, each only its character from `letters`
    property string marked: ""      // the one of them in use
    property string title: ""       // whose menu it is; none with no name
    property string appIcon: ""     // its own icon, or
    property string symbol: ""      // one of sula's
    property string note: ""        // at the right of the name
    property var symbols: ({})      // of commands not known below
    property var letters: ({})      // a character in place of the symbol, by command; "" is the title's
    property var switches: ({})     // of commands that turn something on and off: { on, set }. The menu stays
    property var counts: ({})       // of numbers with less and more: { value, there, least, most, set }. A part of the line over it, there with it
    property var notes: ({})        // at the right of a command: its keys
    property var labels: ({})       // what a command is shown as, when that is not its name: the title of a window
    property string strong: ""      // the command that is the one in use
    property string side: "top"    // of the screen it comes from: it opens away from it
    readonly property bool up: side === "bottom"
    readonly property bool back: side === "right"
    readonly property bool level: centred && Place.isUpright(side)   // beside the pointer, half above it
    property bool centred: false   // over the pointer, not at its right
    property bool open: false
    property bool coming: false   // made and unseen, from the press to when the button is let go
    property real fade: 1   // of the menu it belongs to, when there is one: they go together
    signal chosen(string command)

    function symbolOf(command) {
        const known = {
            "New window": Icons.addBox, "Pin": Icons.pin, "Unpin": Icons.pin, "Close": Icons.close, "Close all": Icons.close,
            "Quit": Icons.quit, "Force quit": Icons.warning, "Disconnect": Icons.offline,
            "Forget this network": Icons.clear, "Forget this device": Icons.clear, "Delete": Icons.clear,
            "Edit bar & widgets": Icons.tune, "Change wallpaper": Icons.image, "Search": Icons.search, "Remove": Icons.close
        };
        return symbols[command] ?? known[command] ?? (/private|incognito/i.test(command) ? Icons.eyeOff : /window/i.test(command) ? Icons.addBox : Icons.more);
    }

    // The arrows, sent by the window that has the keyboard: MenuKeys, or MenuShortcuts
    property int picked: -1
    onOpenChanged: if (open) pick(-1)
    function pick(index) { if (index >= 0) Menus.keyed = true; picked = index; }
    function take(name) {   // the ones of the strip are numbered after the commands
        const count = counts[commands[picked]];
        if (count && (name === "left" || name === "right")) { stepped(name === "left" ? -1 : 1); return; }
        const first = commands.length, last = first + strip.length - 1;
        if (picked >= first && (name === "left" || name === "right")) pick(Math.max(first, Math.min(last, picked + (name === "left" ? -1 : 1))));
        else if (picked >= first && name === "up") pick(first - 1);
        else if (strip.length && (name === "down" && picked === first - 1 || name === "up" && picked < 0)) pick(first + Math.max(0, strip.indexOf(marked)));
        else if (name === "escape" || name === "left") open = false;
        else if (name === "enter") { if (picked >= 0) run(commands[picked] ?? strip[picked - first]); }
        else if ((name === "up" || name === "down") && picked < first) {
            const by = name === "up" ? -1 : 1;
            let to = picked < 0 ? (by > 0 ? 0 : commands.length - 1) : picked + by;
            while (commands[to] === "" || counts[commands[to]]?.there() === false) to += by;
            if (to >= 0 && to < commands.length) pick(to);
        }
    }
    signal stepped(int by)   // of the line picked with the arrows
    function run(command) {
        if (counts[command]) return;
        const toggle = switches[command];
        if (toggle) {
            const on = !toggle.on();
            if (toggle.set(on)) Cove.toggle(on);
            return;
        }
        Cove.tap();
        chosen(command);
        open = false;
    }

    property point at
    function put(x, y) {
        at = Qt.point(Math.round(x), Math.round(y));
        const corner = area.mapToItem(null, at.x, at.y);
        cursor = Qt.point(origin.x + corner.x, origin.y + corner.y);
        waited = false;
    }
    function prepare(x, y) { put(x, y); coming = true; }
    function show(x, y) {
        Cove.tap();
        if (!coming) put(x, y);
        open = true;
        coming = false;
        hurried = false;
    }
    // What opens it again, for something else: at once, or when the one that is there has all but gone. All that says what it
    // is about is set in there, or the one that goes would change. The window stays and only moves, with the picture it took
    // when nothing of this was on the screen: another one would hold what is left of the menu (Hyprland fades it), and stutter.
    property var waiting: null
    function next(job) {
        if (!visible) { job(); return; }
        waiting = job;
        drawing = 0;
        if (!hurried) { from = reveal.value; hurried = true; }
        open = false;
        move();   // it may have barely started: then nothing moves, and nothing else would call this
    }
    function move() {
        if (!waiting || open || clearing > 0 || reveal.value > gone) return;
        clearing = 2;   // one may be on its way already
        reveal.snap();
        box.Window.window.update();
    }
    function turn() {
        if (!open && waiting) {
            drawing = 2;
            waiting();
            if (!open) drawing = 0;   // what it was about is gone
        }
        waiting = null;
        if (drawing > 0) box.Window.window.update();
    }
    // One that goes for another is out of sight sooner: before the spring gets there, but with no cut
    property bool hurried: false
    property real from: 1   // where it was by then
    readonly property real gone: 0.35 * from
    readonly property real seen: hurried ? Math.max(0, (reveal.value - gone) / 0.65) : reveal.value
    // Frames still to draw: empty, before it moves, or what was left of the menu would flash in the new place; then unseen
    // there, as the first ones are slow, and it would start with a jump
    property int clearing: 0
    property int drawing: 0
    Connections {
        target: box.Window.window
        enabled: menu.clearing > 0 || menu.drawing > 0
        function onFrameSwapped() {
            if (menu.clearing > 0) { if (--menu.clearing === 0) menu.turn(); else box.Window.window.update(); }
            else if (--menu.drawing > 0) box.Window.window.update();
        }
    }
    onVisibleChanged: if (!visible) { clearing = 0; hurried = false; }

    property point cursor      // where it opens, on the screen
    property bool waited: false
    readonly property bool liquid: Options.liquid
    readonly property bool apple: ["regular4", "regular4soft", "light", "dark", "tinted"].includes(Options.liquidOptic)   // drawn by thick.frag
    readonly property bool ready: !liquid || waited || (capture.item?.hasContent ?? false)
    Timer { running: (menu.open || menu.coming) && !menu.ready; interval: 150; onTriggered: menu.waited = true }   // no picture: plain tone

    Spring { id: reveal; target: menu.open && menu.ready && menu.drawing === 0 ? 1 : 0; onValueChanged: menu.move() }

    readonly property bool there: open && reveal.value > 0.8 && !reveal.running   // still
    readonly property int pad: 34   // around the box, for its shadow
    readonly property int boxWidth: Math.max(Theme.contextWidth, Math.ceil(lines.implicitWidth) + 2 * Theme.contextPadding)
    // A line that unfolds keeps its whole room in the layout, and in the window: only what is drawn moves. A window that
    // changed size on the way shook, and a layout puts its lines on whole pixels.
    readonly property int tall: Math.round(lines.implicitHeight) + 2 * Theme.contextPadding   // with all unfolded
    readonly property real boxHeight: tall - folded
    readonly property real folded: before(rows.count)
    property int made: 0   // `itemAt` tells no binding when there is another
    function before(index) {   // what is folded over a line
        let sum = made * 0;
        for (let i = 0; i < index; i++) sum += rows.itemAt(i)?.folded ?? 0;
        return sum;
    }
    property real shut: 0   // what was as it opened: beside the pointer, it grows from where it is
    onFoldedChanged: if (reveal.value < 0.01) shut = folded
    // Where the box ends up: at the pointer, slid to fit the screen.
    // The room for the shadow slides with it, so the box stops `pad` short of an edge.
    readonly property int lead: back ? boxWidth : centred && !level ? Math.round(boxWidth / 2) : 0
    readonly property int rise: level ? Math.round((tall - shut) / 2) : 0
    readonly property point place: Qt.point(Math.max(pad, Math.min(cursor.x - lead, (screen?.width ?? 0) - boxWidth - pad)),
        Math.max(pad, Math.min(up ? cursor.y - tall : cursor.y - rise, (screen?.height ?? 0) - tall - pad)))

    visible: open || coming || waiting !== null || reveal.value > 0.005
    readonly property bool shown: open || reveal.value > 0.005
    color: "transparent"
    anchor.item: area
    anchor.rect { x: menu.at.x - menu.lead - menu.pad; y: menu.at.y - menu.rise + (menu.up ? menu.pad : -menu.pad); width: 1; height: 1 }
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: (up ? Edges.Top : Edges.Bottom) | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: boxWidth + 2 * pad
    implicitHeight: tall + 2 * pad
    mask: Region { x: menu.pad; y: menu.pad; width: menu.shown ? menu.boxWidth : 0; height: menu.shown ? Math.round(menu.boxHeight) : 0 }   // not `item`: it kept the first, small size
    // Hyprland blurs popups wherever something is drawn, the shadow too: a hard cut around the box. Asked
    // for only under it (as it grows), which is all that the matte plate needs.
    BackgroundEffect.blurRegion: Region {
        x: menu.pad + Math.round(menu.boxWidth * (1 - menu.grown) * (menu.back ? 1 : menu.centred && !menu.level ? 0.5 : 0))
        y: menu.pad + Math.round(menu.boxHeight * (1 - menu.grown) * (menu.up ? 1 : menu.level ? 0.5 : 0))
        width: menu.shown ? Math.round(menu.boxWidth * menu.grown) : 0
        height: menu.shown ? Math.round(menu.boxHeight * menu.grown) : 0
        radius: Theme.contextRadius
    }
    readonly property real grown: Math.min(1, 0.7 + 0.3 * reveal.still(1))

    ClickGuard {}
    MenuShortcuts { on: menu.open; onPressed: name => menu.take(name) }   // Hyprland may give the keys to this window, not to the one it is of

    Loader {   // what is behind, as it was when this opened; it is not drawn yet
        id: capture
        active: menu.liquid && menu.visible
        sourceComponent: Item {
            readonly property bool hasContent: view.hasContent
            readonly property alias soft: soft
            readonly property int margin: 48   // for the blur
            ScreencopyView { id: view; width: menu.screen.width; height: menu.screen.height; captureSource: menu.screen; live: false }
            ShaderEffectSource {
                id: crop
                sourceItem: view
                hideSource: true
                visible: false
                width: menu.boxWidth + 2 * parent.margin
                height: menu.tall + 2 * parent.margin
                sourceRect: Qt.rect(menu.place.x - parent.margin, menu.place.y - parent.margin, width, height)
                textureSize: Qt.size(width, height)
                live: true
            }
            MultiEffect {
                id: soft
                width: crop.width; height: crop.height
                source: crop
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: menu.apple ? 16 : 48   // R4 scatters as Apple's small menus: about 6 px
                visible: false
                layer.enabled: true
            }
        }
    }

    Item {
        id: box
        x: menu.pad; y: menu.pad
        width: menu.boxWidth
        height: menu.boxHeight
        opacity: Math.max(menu.coming || menu.drawing > 0 ? 0.0015 : 0, Math.min(1, menu.seen)) * menu.fade   // as GlassReady.unseen
        scale: 0.7 + 0.3 * reveal.still(1)
        transformOrigin: menu.level ? (menu.back ? Item.Right : Item.Left)
            : menu.back ? Item.TopRight
            : menu.centred ? (menu.up ? Item.Bottom : Item.Top)
            : menu.up ? Item.BottomLeft : Item.TopLeft

        Loader {
            anchors.fill: parent
            anchors.margins: -menu.pad
            active: menu.liquid && !!capture.item && capture.item.hasContent
            sourceComponent: ShaderEffect {
                readonly property real pad: menu.pad
                readonly property real radius: Theme.contextRadius
                readonly property size size: Qt.size(menu.boxWidth, menu.boxHeight)
                readonly property point origin: Qt.point(capture.item.margin, capture.item.margin)
                readonly property size whole: Qt.size(menu.boxWidth + 2 * capture.item.margin, menu.tall + 2 * capture.item.margin)
                readonly property real through: BarTone.through
                readonly property color tint: Theme.darkPopup
                readonly property Item behind: menu.plate
                readonly property real optic: ({ regular4: 3, regular4soft: 4, light: 5, dark: 6, tinted: 7 })[Options.liquidOptic] ?? 0
                readonly property real cap: Theme.liquidCap
                readonly property real lift: BarTone.lift(Options.liquidOptic)
                readonly property color stain: BarTone.stain(Options.liquidOptic)
                readonly property vector3d shade: Qt.vector3d(Theme.smallShadowStrength, Theme.smallShadowReach, Theme.smallShadowDrop)
                readonly property vector3d contact: Qt.vector3d(Theme.contactShadowStrength, Theme.contactShadowReach, Theme.contactShadowDrop)
                fragmentShader: Qt.resolvedUrl("../../common/thick.frag.qsb")
            }
        }
        RectangularShadow {   // low, as in the liquid glass (thick.frag)
            visible: plateBox.visible
            anchors.fill: parent
            offset.y: Theme.smallShadowDrop
            radius: Theme.contextRadius
            blur: Theme.smallShadowReach
            color: Qt.rgba(0, 0, 0, Theme.smallShadowStrength)   // under what Hyprland blurs
        }
        RectangularShadow {
            visible: plateBox.visible
            anchors.fill: parent
            offset.y: Theme.contactShadowDrop
            radius: Theme.contextRadius
            blur: Theme.contactShadowReach
            color: Qt.rgba(0, 0, 0, Theme.contactShadowStrength)
        }
        Rectangle {
            id: plateBox
            visible: !menu.liquid || menu.waited && !(capture.item?.hasContent ?? false)
            anchors.fill: parent
            radius: Theme.contextRadius
            color: Options.light ? Theme.paperPopup : menu.liquid ? Theme.darkPopup : BarTone.popup
            border { width: 1; color: Theme.outline }
        }

        ColumnLayout {
            id: lines
            x: Theme.contextPadding; y: Theme.contextPadding
            width: parent.width - 2 * x
            spacing: 0

            Item {   // whose menu it is
                visible: menu.title !== ""
                Layout.fillWidth: true
                implicitWidth: Theme.menuIndent + name.width + aside.implicitWidth + 36
                implicitHeight: Theme.menuRowHeight + Theme.contextGap
                AppIcon {
                    visible: menu.appIcon !== ""
                    x: 9; y: (Theme.menuRowHeight - height) / 2
                    width: Theme.contextAppIcon; height: width
                    source: menu.appIcon
                }
                Icon { visible: menu.appIcon === "" && menu.symbol !== ""; x: 10; y: (Theme.menuRowHeight - height) / 2; path: menu.symbol; size: Theme.smallIconSize }
                Label {
                    visible: text !== ""
                    x: 10
                    width: Theme.smallIconSize
                    height: Theme.menuRowHeight
                    horizontalAlignment: Text.AlignHCenter
                    text: menu.letters[""] ?? ""
                    font.pixelSize: Theme.smallIconSize
                }
                Label {
                    id: name
                    x: 8 + Theme.menuIndent
                    height: Theme.menuRowHeight
                    width: Math.min(implicitWidth, Theme.contextWidth)
                    elide: Text.ElideRight
                    text: menu.title
                    font.weight: Theme.strongWeight
                }
                Label { id: aside; anchors { right: parent.right; rightMargin: 10 } height: Theme.menuRowHeight; text: menu.note; color: Theme.dimmed }
                Rectangle { x: 10; y: Theme.menuRowHeight + 4; width: parent.width - 20; height: 1; color: Theme.outline }
            }
            Repeater {
                id: rows
                onItemAdded: menu.made++
                onItemRemoved: menu.made++
                model: menu.commands
                Item {   // its room
                    id: slot
                    required property string modelData
                    required property int index
                    readonly property real folded: line.count ? implicitHeight * (1 - Math.max(0, Math.min(1, line.unfolded))) : 0
                    Layout.fillWidth: true
                    implicitWidth: line.implicitWidth
                    implicitHeight: modelData ? Theme.menuRowHeight : Theme.contextGap
                    Item {
                        id: line
                        readonly property string modelData: slot.modelData
                        readonly property int index: slot.index
                        width: slot.width
                        y: -menu.before(index)
                        readonly property var toggle: menu.switches[modelData] ?? null
                        readonly property var count: menu.counts[modelData] ?? null
                        readonly property alias unfolded: unfold.value
                        visible: unfold.value > 0.01
                        clip: unfold.value < 1
                        opacity: unfold.veil() * Math.min(1, unfold.value)
                        // From a bar at the bottom the menu could only grow upwards, and what was clicked would leave the
                        // pointer: there the line is always in it, dimmed while it has nothing to say
                        readonly property bool able: line.count?.there() !== false
                        Spring { id: unfold; moves: true; target: line.able || menu.up ? 1 : 0 }
                        Spring { id: lit; target: line.able ? 1 : 0 }
                        implicitWidth: Theme.menuIndent + label.wide + 20 + (count ? stepper.implicitWidth : toggle ? 30 + Theme.menuIndent : keys.text !== "" ? keys.implicitWidth + Theme.menuIndent : 0)
                        height: slot.implicitHeight - slot.folded

                        Rectangle {
                            visible: !line.modelData
                            x: 10; width: parent.width - 20; height: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.outline
                        }
                        Rectangle {
                            id: pressHighlight
                            visible: line.modelData !== ""
                            anchors.fill: parent
                            radius: Theme.contextRowRadius
                            color: Theme.highlight
                            opacity: glow.value
                            transform: Scale {
                                origin.y: pressHighlight.height / 2
                                yScale: push.factor
                            }
                            PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
                            QuickSpring { id: glow; quick: true; target: mouse.containsMouse && !line.count && !Menus.keyed || menu.picked === line.index ? 1 : 0 }
                        }
                        Label {
                            visible: text !== ""
                            x: 10; width: Theme.smallIconSize; height: parent.height
                            horizontalAlignment: Text.AlignHCenter
                            text: line.modelData ? menu.letters[line.modelData] ?? "" : ""
                            font.pixelSize: Theme.smallIconSize
                        }
                        Icon {
                            visible: line.modelData !== "" && !line.count && !(line.modelData in menu.letters)
                            x: 10; anchors.verticalCenter: parent.verticalCenter
                            path: menu.symbolOf(line.modelData)
                            size: Theme.smallIconSize
                        }
                        Label {
                            id: label
                            readonly property real wide: line.modelData in menu.labels ? Math.min(Math.ceil(implicitWidth), Theme.contextWidth) : implicitWidth
                            x: 8 + Theme.menuIndent
                            width: wide
                            height: parent.height
                            elide: Text.ElideRight
                            text: menu.labels[line.modelData] ?? line.modelData
                            color: BarTone.between(Theme.disabled, Theme.text, lit.value)
                            font.weight: line.modelData !== "" && line.modelData === menu.strong ? Theme.strongWeight : Theme.normalWeight
                        }
                        Label { id: keys; anchors { right: parent.right; rightMargin: 10 } height: parent.height; text: menu.notes[line.modelData] ?? ""; color: BarTone.lit(glow.value) }
                        Loader {
                            active: line.toggle !== null
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            sourceComponent: Switch { on: line.toggle.on() }
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            enabled: menu.open && line.modelData !== ""
                            hoverEnabled: true
                            property point last: Qt.point(-1, -1)   // the pointer takes over from the arrows, once it really moves
                            onPositionChanged: e => {
                                if (menu.picked >= 0 && last.x >= 0 && (e.x !== last.x || e.y !== last.y)) { menu.picked = -1; Menus.keyed = false; }
                                last = Qt.point(e.x, e.y);
                            }
                            onClicked: menu.run(line.modelData)
                        }
                        Stepper {
                            id: stepper
                            visible: line.count !== null
                            enabled: menu.open && line.able
                            able: lit.value
                            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            value: line.count?.value() ?? 0
                            least: line.count?.least ?? 0
                            most: line.count?.most ?? 0
                            onChosen: value => line.count.set(value)
                            Connections { target: line.count ? menu : null; function onStepped(by) { if (menu.picked === line.index) stepper.step(by); } }
                        }
                    }
                }
            }
            Item {
                visible: menu.strip.length > 0
                Layout.fillWidth: true
                implicitHeight: Theme.contextGap
                transform: Translate { y: -menu.folded }
                Rectangle { x: 10; width: parent.width - 20; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.outline }
            }
            RowLayout {
                visible: menu.strip.length > 0
                transform: Translate { y: -menu.folded }
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: menu.strip
                    Item {
                        id: piece
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitWidth: Theme.launcherRow
                        implicitHeight: Theme.launcherRow
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.contextRowRadius
                            color: Theme.highlight
                            opacity: Math.max(lit.value, menu.marked === piece.modelData ? 0.5 : 0)
                            QuickSpring { id: lit; quick: true; target: spot.containsMouse && !Menus.keyed || menu.picked === menu.commands.length + piece.index ? 1 : 0 }
                        }
                        Label {
                            anchors.centerIn: parent
                            text: menu.letters[piece.modelData] ?? ""
                            font.pixelSize: Theme.largeIconSize
                            scale: tap.factor
                            PressSpring { id: tap; held: spot.pressed }
                        }
                        MouseArea {
                            id: spot
                            anchors.fill: parent
                            enabled: menu.open
                            hoverEnabled: true
                            property point last: Qt.point(-1, -1)
                            onPositionChanged: e => {
                                if (menu.picked >= 0 && last.x >= 0 && (e.x !== last.x || e.y !== last.y)) { menu.picked = -1; Menus.keyed = false; }
                                last = Qt.point(e.x, e.y);
                            }
                            onClicked: menu.run(piece.modelData)
                        }
                    }
                }
            }
        }
    }
    readonly property var plate: capture.item?.soft ?? null
}
