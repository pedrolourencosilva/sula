import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.common.state

// the chosen window at its own size, right where it is, over the rest darkened, after fSwitcher's "Full screen".
// Nothing changes in Hyprland until the key is let go. One on another screen shows in the middle of this one. A capture is as large
// as its window, so only the chosen one is kept, and the next that Tab gives, captured ahead: from one to the other there is no motion.
Item {
    id: full
    required property var screen
    signal picked
    readonly property int settle: Theme.previewWait
    readonly property real unseen: 0.0015
    readonly property real dark: Theme.previewShade
    readonly property bool on: Switcher.shown && Switcher.open
    property int rounding: 0   // of Hyprland's windows
    Process {
        running: true
        command: ["hyprctl", "getoption", "decoration:rounding", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { full.rounding = JSON.parse(text).int ?? 0; } catch (e) {} } }
    }
    readonly property var chosen: shots.count > 0 ? shots.itemAt(Switcher.selected) : null

    // The one in sight: the one before stays until the chosen one is here, but not for long
    property int showing: -1
    readonly property bool come: chosen !== null && chosen.ready
    function turn() { if (come) showing = Switcher.selected; }
    onComeChanged: Qt.callLater(turn)     // not at once: `needed` follows from `showing`, and this can run while it is worked out
    onChosenChanged: Qt.callLater(turn)
    Timer { interval: 200; running: full.on && !full.come; onTriggered: full.showing = -1 }
    Connections { target: Switcher; function onWindowsChanged() { full.showing = -1; } }
    OpenSpring { id: shade; target: full.on && (full.showing >= 0 || shade.value > 0.01) ? 1 : 0 }
    Rectangle { anchors.fill: parent; color: "black"; opacity: full.dark * Math.max(0, Math.min(1, shade.value)); visible: opacity > 0 }

    Repeater {
        id: shots
        model: Switcher.windows
        Item {
            id: shot
            required property var modelData
            required property int index
            readonly property bool now: index === Switcher.selected
            readonly property bool next: (full.chosen?.ready ?? false) && index === (Switcher.selected + 1) % shots.count
            readonly property bool needed: now || next || index === full.showing
            property var source: null
            property int tries: 0
            Timer {   // a capture that fails says nothing: asked for again, a few times
                interval: 150
                running: full.on && shot.source !== null && !shot.ready
                onTriggered: { shot.source = null; shot.tries++; }
            }
            readonly property bool ready: view.item?.hasContent ?? false
            readonly property size shape: {   // points; as captured once it is here
                const got = view.item?.sourceSize;
                return ready && got.width > 0 && !here ? Qt.size(got.width / Screen.devicePixelRatio, got.height / Screen.devicePixelRatio)
                    : Qt.size(Math.max(1, modelData.size[0]), Math.max(1, modelData.size[1]));
            }
            readonly property bool here: modelData.at[0] < full.screen.x + full.screen.width && modelData.at[0] + modelData.size[0] > full.screen.x
                && modelData.at[1] < full.screen.y + full.screen.height && modelData.at[1] + modelData.size[1] > full.screen.y
            readonly property real fit: here ? 1 : Math.min(1, 0.9 * full.width / shape.width, 0.9 * full.height / shape.height)
            width: shape.width * fit
            height: shape.height * fit
            x: here ? modelData.at[0] - full.screen.x : (full.width - width) / 2
            y: here ? modelData.at[1] - full.screen.y : (full.height - height) / 2
            z: index === full.showing ? 1 : 0

            visible: source !== null
            opacity: index === full.showing && ready ? 1 : full.unseen   // from one to the other in one frame
            Timer {
                interval: full.settle
                running: full.on && Captures.calm && (shot.now || shot.next) && shot.source === null && shot.tries < 4
                onTriggered: {
                    if (shot.modelData.size[0] < 1 || shot.modelData.size[1] < 1) return;
                    shot.source = Hyprland.toplevels.values.find(w => "0x" + w.address === shot.modelData.address)?.wayland ?? null;
                }
            }
            readonly property bool over: !needed
            onOverChanged: if (over) Qt.callLater(drop)
            function drop() { if (over) source = null; }   // the capture goes with it
            ClippingRectangle {
                anchors.fill: parent
                radius: full.rounding
                color: "transparent"
                Loader {
                    id: view
                    anchors.fill: parent
                    active: shot.source !== null
                    sourceComponent: ScreencopyView { captureSource: shot.source; live: false; }
                }
            }
            MouseArea { anchors.fill: parent; enabled: full.on && shot.now; onClicked: full.picked() }
        }
    }
}
