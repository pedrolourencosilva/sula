import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// What is behind a part of the screen, for the liquid glass: a window cannot see what Hyprland draws under it.
// Over windows, it is a picture of the screen, taken with shoot() just before the glass shows: whole, with what is
// seen through them (a picture of one window comes over black). With none, the wallpaper, read from its file. Both are
// cut to this part and the rest let go. It is only a texture: nothing shows here, and nothing runs after.
Item {
    id: drop
    required property var screen
    property bool on: true              // whether there is liquid glass to fill
    property bool wanted: on            // whether it shows
    property bool windows: true         // whether there are windows over it
    property real across: 0             // where this is on the screen
    property real down: 0
    readonly property Item texture: whole
    readonly property size room: Qt.size(width, height)

    // The last picture of each view of the screen (a workspace and its windows) is kept, for when it changes with the
    // glass showing: no new one can be taken then, it would have the glass in it. The glass lets go of the old one first.
    readonly property string scenery: {
        const monitor = Hyprland.monitorFor(screen);
        const special = Dock.specials[screen.name] ?? monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        return [monitor?.activeWorkspace?.id, special, width, height, ...Hyprland.toplevels.values
            .filter(w => w.workspace && (w.workspace === monitor?.activeWorkspace || (special && w.workspace.name === special)))
            .map(w => w.address).sort()].join("|");
    }
    onSceneryChanged: if (arrive.value > 0) change.restart()
    Timer { id: change; interval: Theme.liquidChange }
    property var kept: ["", "", "", ""]   // whose picture each cut has, and which was used last
    property var used: [0, 0, 0, 0]
    readonly property int current: view.active ? filling : kept.indexOf(scenery)
    property int filling: -1

    readonly property bool shot: view.item?.hasContent ?? false   // the picture of the screen came, before it is cut
    function shoot() {
        const was = kept.indexOf(scenery);
        filling = was >= 0 ? was : used.indexOf(Math.min(...used));
        kept = kept.map((key, i) => i === filling ? "" : key);   // its name comes with the picture
        used = used.map((time, i) => i === filling ? Date.now() : time);
        change.stop();
        view.active = false;
        view.active = on;
    }
    function forget() { view.active = false; }

    readonly property string wish: on && width > 0 && height > 0 && WallpaperFile.path !== ""
        ? [WallpaperFile.path, across, down, width, height, screen.width, screen.height].join("|") : ""
    property string taken: ""           // the wallpaper that `paper` has

    readonly property bool complete: on && wanted
        && !change.running
        && (windows ? current >= 0 && (shot || !view.active) : wish !== "" && (taken === wish || image.item?.status === Image.Ready))
    readonly property real ready: Math.max(0, Math.min(1, arrive.value))
    Spring { id: arrive; target: drop.complete ? 1 : 0 }

    // Keeps its part of `sourceItem`, drawn once
    component Cut: ShaderEffectSource {
        anchors.fill: parent
        live: false
    }

    Item {
        id: scene
        anchors.fill: parent
        clip: true

        Item {
            id: wall
            anchors.fill: parent
            visible: !drop.windows && image.active
            Loader {
                id: image
                active: drop.wanted && !drop.windows && drop.wish !== "" && drop.taken !== drop.wish
                x: -drop.across
                y: -drop.down
                sourceComponent: Image {   // as the process of the wallpaper draws it
                    width: drop.screen.width
                    height: drop.screen.height
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: width   // no more: the glass softens it
                    asynchronous: true
                    cache: false
                    source: "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/")
                    onStatusChanged: if (status === Image.Ready) { paper.wish = drop.wish; paper.scheduleUpdate(); }
                }
            }
        }
        Cut {
            id: paper
            property string wish: ""
            sourceItem: wall
            visible: !drop.windows
            onScheduledUpdateCompleted: if (wish !== "" && wish === drop.wish) drop.taken = wish
        }
        Item {
            id: glance
            anchors.fill: parent
            visible: drop.windows && view.active
            Loader {
                id: view
                active: false
                x: -drop.across
                y: -drop.down
                sourceComponent: ScreencopyView {
                    width: drop.screen.width
                    height: drop.screen.height
                    captureSource: drop.screen
                    live: false
                    onHasContentChanged: if (hasContent) parts.itemAt(drop.filling)?.scheduleUpdate()
                }
            }
        }
        Repeater {
            id: parts
            model: 4
            Cut {
                required property int index
                sourceItem: glance
                visible: drop.windows && drop.current === index
                onScheduledUpdateCompleted: {
                    if (!view.item?.hasContent || index !== drop.filling) return;
                    drop.kept = drop.kept.map((key, i) => i === index ? drop.scenery : key);
                    view.active = false;
                }
            }
        }
    }
    ShaderEffectSource {
        id: whole
        anchors.fill: parent
        visible: false
        sourceItem: drop.on ? scene : null
        hideSource: true
        mipmap: true
        smooth: true
    }
}
