import QtQuick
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

    readonly property bool shot: view.item?.hasContent || cut   // the picture of the screen came
    property bool cut: false            // and only its part is left
    function shoot() { cut = false; view.active = false; view.active = on; }
    function forget() { view.active = false; cut = false; }

    readonly property string wish: on && width > 0 && height > 0 && WallpaperFile.path !== ""
        ? [WallpaperFile.path, across, down, width, height, screen.width, screen.height].join("|") : ""
    property string taken: ""           // the wallpaper that `paper` has

    readonly property bool complete: on && wanted
        && (windows ? shot : wish !== "" && (taken === wish || image.item?.status === Image.Ready))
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
                    onHasContentChanged: if (hasContent) part.scheduleUpdate()
                }
            }
        }
        Cut {
            id: part
            sourceItem: glance
            visible: drop.windows
            onScheduledUpdateCompleted: if (view.item?.hasContent) { drop.cut = true; view.active = false; }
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
