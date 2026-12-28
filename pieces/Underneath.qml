import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.common.state

// What is under a strip of the screen with no sula in it: the wallpaper and the windows there, each window captured on
// its own (a capture of the screen would hold the dock itself), then blurred once. Taken again only when the windows
// change (Hyprland's events), never at each frame: what moves inside a window waits for the next event.
// For the edge of the dock's glass over windows (AppGlass, Options.dockOptic "clear").
Item {
    id: under
    required property var screen
    required property rect part        // the strip, in the screen's own points
    property bool blurred: true    // no: softened only, and the glass blurs the rest
    property Item wallpaper: null      // the wallpaper's Image, as the screen crops it (AppGlass has it)
    readonly property real density: blurred ? 0.5 : 1   // texels in one point: it is blurred anyway
    readonly property Item picture: soft
    // Hyprland draws windows see-through over its blur; their pictures come solid: drawn here as it draws them
    property real activeOpacity: 1
    property real inactiveOpacity: 1
    Process {
        running: true
        command: ["sh", "-c", "hyprctl -j getoption decoration:active_opacity; echo; hyprctl -j getoption decoration:inactive_opacity"]
        stdout: StdioCollector { onStreamFinished: under.readOpacity(text) }
    }
    function readOpacity(text) {
        const values = [], find = /"float":\s*([0-9.]+)/g;   // QML's JavaScript has no matchAll
        for (let m = find.exec(text); m; m = find.exec(text)) values.push(Number(m[1]));
        if (values.length > 0) activeOpacity = values[0];
        if (values.length > 1) inactiveOpacity = values[1];
    }
    property int got: 0   // windows whose picture came
    readonly property bool ready: shots.count > 0 && got >= shots.count
    function recount() {
        let n = 0;
        for (let i = 0; i < shots.count; i++) if (shots.itemAt(i)?.hasContent) n++;
        got = n;
    }

    // The windows over the strip on the workspace shown, those that float last
    readonly property var monitor: Hyprland.monitorFor(screen)
    ScriptModel {
        id: windows
        values: Hyprland.toplevels.values.filter(window => {
            const ipc = window.lastIpcObject, at = ipc?.at, size = ipc?.size;
            if (!window.wayland || !window.workspace || window.workspace !== under.monitor?.activeWorkspace || !at || !size || ipc.hidden) return false;
            if (size[0] < 1 || size[1] < 1) return false;   // Hyprland gives a crowded one a negative size, and a capture of it ends the shell
            const x = at[0] - under.screen.x, y = at[1] - under.screen.y;
            return y + size[1] > under.part.y && y < under.part.y + under.part.height && x < under.part.x + under.part.width && x + size[0] > under.part.x;
        }).sort((a, b) => (a.lastIpcObject.floating ? 1 : 0) - (b.lastIpcObject.floating ? 1 : 0))
    }

    Item {
        id: scene
        width: under.part.width
        height: under.part.height
        clip: true
        visible: false
        Image {   // the wallpaper as the screen crops it, small: it is blurred
            x: -under.part.x
            y: -under.part.y
            width: under.screen.width
            height: under.screen.height
            source: under.wallpaper?.source ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1280
            asynchronous: true
        }
        Repeater {
            id: shots
            model: windows
            onCountChanged: under.recount()
            ScreencopyView {
                required property var modelData
                // A capture that fails (a window that has just opened, with nothing drawn yet) ends for good, and says nothing: with
                // no picture, only a new source starts another. A few tries by itself, then one at each event.
                property bool on: false
                property int tries: 0
                function insist() { if (!hasContent && tries < 5) { tries++; settle.restart(); } }
                function take() {
                    if (!Captures.calm) { settle.restart(); return; }
                    if (hasContent) { captureFrame(); return; }
                    on = false;
                    on = true;
                    insist();
                }
                // One that comes under the strip because another closed waits as well
                Component.onCompleted: { if (Captures.calm) on = true; insist(); }
                readonly property var ipc: modelData.lastIpcObject
                x: ipc.at[0] - under.screen.x - under.part.x
                y: ipc.at[1] - under.screen.y - under.part.y
                width: ipc.size[0]
                height: ipc.size[1]
                captureSource: on ? modelData.wayland : null
                live: false
                opacity: modelData.activated ? under.activeOpacity : under.inactiveOpacity
                constraintSize: Qt.size(Math.ceil(width * under.density), Math.ceil(height * under.density))
                onHasContentChanged: { if (hasContent) tries = 0; else insist(); under.recount(); }
                Component.onDestruction: Qt.callLater(under.recount)
            }
        }
    }
    ShaderEffectSource {
        id: flat
        sourceItem: scene
        hideSource: true
        visible: false
        width: scene.width
        height: scene.height
        textureSize: Qt.size(Math.ceil(scene.width * under.density), Math.ceil(scene.height * under.density))
    }
    MultiEffect {
        id: soft
        width: flat.width
        height: flat.height
        source: flat
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        // At half the points: about Hyprland's usual blur, so the edge meets the blurred middle. Else just enough for the samples of the
        // glass (liquid.frag, SOFT) to have no gaps between them: letters came out as dots
        blurMax: under.blurred ? 32 : 10
        visible: false
        layer.enabled: true
    }

    // Taken again a moment after the windows change, not while they move
    function again() { for (let i = 0; i < shots.count; i++) shots.itemAt(i)?.take(); }
    Timer { id: settle; interval: 250; onTriggered: under.again() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["workspacev2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode", "activewindowv2", "fullscreen"].includes(event.name))
                settle.restart();
        }
    }
}
