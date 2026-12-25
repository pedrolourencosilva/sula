import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.options
import qs.services
import qs.state

// The settings window going up into the bar for the Edit bar, and coming back at Done. A picture of it
// is put on a layer in its place, the window is unmapped and the picture bends into the bar; the way
// back is the reverse. Where that cannot be done the window just closes and opens again.
Scope {
    id: genie
    required property var window   // the FloatingWindow of the settings

    property rect at             // of the window with its border, on its screen
    property point corner        // and in the desktop, to put it back
    property string address      // Hyprland's name for it
    property bool floating: false
    property var screen: genie.window.screen
    property string target: ""   // the screen whose bar is edited
    property bool wanted: false  // the click waits for the picture
    property bool covering: false   // the picture stands in for the window
    property bool up: false         // on its way into the bar, or there
    property bool leaving: false    // on its way back
    property bool shade: false      // our shadow, while there is no window to give one
    property double pressedAt: 0

    Component.onCompleted: Arrange.genie = genie
    Component.onDestruction: {
        if (Arrange.genie === genie) Arrange.genie = null;
        if (covering) still(false);
    }

    Spring {
        id: go
        target: genie.up ? 1 : 0
        // Once arrived: it is out of sight under the desktop, and Hyprland does so much as a window goes that it
        // stopped the way up for 40 to 60 ms (measured 2026-12-23).
        onRunningChanged: if (!running && genie.up) genie.window.visible = false
        onValueChanged: if (genie.leaving && value < 0.002) genie.landed()
    }
    function landed() {
        leaving = false;
        go.snap();
        shade = false;
        window.visible = true;
        settle.restart();
    }
    readonly property real flown: Math.max(0, Math.min(1, go.value))

    // While it goes and comes, Hyprland animates neither the window nor this layer.
    function still(on) {
        Quickshell.execDetached(["hyprctl", "eval",
            'sula_genie = sula_genie or hl.window_rule({ match = { title = "^(' + AppNames.settingsName + ')$" }, no_anim = true }) '
            + 'sula_genie:set_enabled(' + on + ') '
            + 'sula_genie_layer = sula_genie_layer or hl.layer_rule({ match = { namespace = "^(sula-genie)$" }, no_anim = true })']);
    }

    function prepare() {   // as the button goes down
        if (covering) return;
        pressedAt = Date.now();
        still(true);
        loader.item?.look();
        where.running = true;
    }
    function drop() {      // let go elsewhere
        if (covering || wanted) return;
        loader.item?.rest();
        still(false);
    }
    function leave(on) {
        if (covering || wanted) return;
        target = on;
        if (!loader.item) { Arrange.start(on); return; }
        wanted = true;
        shoot.interval = Math.max(1, 60 - (Date.now() - pressedAt));   // time for a fresh frame and the place
        shoot.restart();
    }
    Timer {
        id: shoot
        onTriggered: {
            genie.wanted = false;
            if (!loader.item || genie.at.width <= 0 || !loader.item.take()) { genie.still(false); Arrange.start(genie.target); }
        }
    }
    // The desktop comes over the windows first, under the picture, which waits for it: with three layers of the whole
    // screen over all that and its blur, the first six frames of the way up took 15 to 36 ms (measured 2026-12-23).
    property bool waiting: false
    Timer { id: rise; interval: 150; onTriggered: genie.lift() }   // no bar on that screen
    function lift() {
        if (!waiting) return;
        waiting = false;
        rise.stop();
        up = true;
    }
    Timer {
        id: settle
        interval: 120
        onTriggered: {
            if (!genie.floating) { uncover.restart(); return; }
            place.command = ["hyprctl", "eval", 'hl.dispatch(hl.dsp.window.move({ x = ' + genie.corner.x + ', y = ' + genie.corner.y
                + ', window = "address:' + genie.address + '" }))'];
            where.again = true;   // the window that came back has another address
            where.running = true;
        }
    }
    Process { id: place; onExited: uncover.restart() }
    Timer { id: uncover; interval: 120; onTriggered: { genie.covering = false; genie.still(false); } }

    Connections {
        target: Arrange
        function onEditingChanged() {
            if (Arrange.editing) return;
            genie.lift();
            if (!genie.up) return;
            genie.leaving = true;
            genie.up = false;
            if (go.value < 0.002) genie.landed();   // it had not left
            else genie.window.visible = false;      // back half way: only the picture shows
        }
        function onVeiledChanged() { if (Arrange.veiled === genie.target) genie.lift(); }
    }

    Process {
        id: where
        property bool again: false   // only to move it where it was
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = JSON.parse(text).find(c => c.pid === Quickshell.processId && c.title === AppNames.settingsName);
                if (where.again) {
                    where.again = false;
                    if (!found) { uncover.restart(); return; }
                    genie.address = found.address;
                    place.command = ["hyprctl", "eval", 'hl.dispatch(hl.dsp.window.move({ x = ' + genie.corner.x + ', y = ' + genie.corner.y
                        + ', window = "address:' + found.address + '" }))'];
                    place.running = true;
                    return;
                }
                const s = found && Quickshell.screens.find(s => found.at[0] >= s.x && found.at[0] < s.x + s.width
                    && found.at[1] >= s.y && found.at[1] < s.y + s.height);
                if (!s) return;
                genie.screen = s;
                genie.address = found.address;
                genie.floating = found.floating && found.fullscreen === 0;
                genie.corner = Qt.point(found.at[0], found.at[1]);
                genie.at = Qt.rect(found.at[0] - s.x - 1, found.at[1] - s.y - 1, found.size[0] + 2, found.size[1] + 2);
            }
        }
    }

    // A screen's worth of picture and of layer: held from the first time Bar & dock is in sight until
    // the settings close, so that the first click costs what the others do.
    LazyLoader {
        id: loader
        property bool armed: false
        readonly property bool seen: Settings.page === "bar-dock"
        onSeenChanged: if (seen) armed = true
        Component.onCompleted: armed = seen
        active: armed

        PanelWindow {
            id: layer
            function look() { view.live = true; }
            function rest() { view.live = false; }
            function take() {
                view.live = false;
                if (!view.hasContent) return false;
                shot.scheduleUpdate();
                genie.shade = true;
                genie.covering = true;
                genie.waiting = true;
                rise.restart();
                Arrange.start(genie.target, true);
                return true;
            }
            property bool warm: true   // the mesh is drawn once, out of sight, as it is made
            readonly property real density: Hyprland.monitorFor(screen)?.lastIpcObject?.scale ?? screen.devicePixelRatio
            Component.onCompleted: view.live = true
            Timer { running: true; interval: 200; onTriggered: { view.live = false; shot.scheduleUpdate(); layer.warm = false; } }

            screen: genie.screen
            color: "transparent"
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-genie"
            mask: Region { item: genie.covering && (go.running || !genie.up) ? everywhere : null }   // only while it moves
            Item { id: everywhere; anchors.fill: parent }
            ScreencopyView { id: view; width: layer.width; height: layer.height; captureSource: layer.screen; live: false }
            ShaderEffectSource {
                id: shot
                visible: false
                sourceItem: view
                hideSource: true
                sourceRect: layer.warm ? Qt.rect(0, 0, 8, 8) : genie.at
                textureSize: Qt.size(genie.at.width * layer.density, genie.at.height * layer.density)
                live: false
            }
            RectangularShadow {
                x: genie.at.x
                y: genie.at.y
                width: genie.at.width
                height: genie.at.height
                radius: 16
                blur: 40
                color: Qt.alpha("black", Theme.shadowStrength)
                opacity: 1 - Math.min(1, 6 * genie.flown)
                visible: genie.covering && genie.shade && opacity > 0
            }
            ShaderEffect {   // one mesh, bent: nothing else is drawn again while it moves
                anchors.fill: parent
                visible: layer.warm || genie.covering && genie.flown < 0.999
                mesh: GridMesh { resolution: Place.upright ? Qt.size(48, 16) : Qt.size(16, 48) }
                readonly property Item source: shot
                readonly property real t: Accessibility.reduceMotion ? 0 : genie.flown   // with Reduce motion it only fades
                opacity: Accessibility.reduceMotion ? 1 - genie.flown : 1
                readonly property real bar: Theme.barHeight
                readonly property real neck: 90
                readonly property real aim: (Place.upright ? height : width) / 2
                readonly property vector4d room: Qt.vector4d(width, height, ["top", "bottom", "left", "right"].indexOf(Place.bar), 0)
                readonly property vector4d home: layer.warm ? Qt.vector4d(0, -20, 8, 8)
                    : Qt.vector4d(genie.at.x, genie.at.y, genie.at.width, genie.at.height)
                readonly property size size: Qt.size(genie.at.width, genie.at.height)
                vertexShader: Qt.resolvedUrl("../common/genie.vert.qsb")
                fragmentShader: Qt.resolvedUrl("../common/genie.frag.qsb")
            }
        }
    }
}
