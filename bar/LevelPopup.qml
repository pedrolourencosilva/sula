import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.common

// What shows when a key changes the volume, the microphone, the brightness, Caps Lock or the keyboard's layout: glass that
// flows out of the middle of the bar, standing with an upright one. Nothing exists while closed.
Scope {
    id: popup
    required property var screen

    readonly property bool asked: Levels.screenName === screen.name
    readonly property bool open: asked && (Levels.kind !== "brightness" || (backlight.item?.max ?? 0) > 0)
    // What was asked for last, also while it goes back up.
    property string kind: ""
    onAskedChanged: update()
    Connections { target: Levels; function onKindChanged() { popup.update(); } }
    function update() {
        if (!asked || kind === Levels.kind) return;
        if (reveal.value > 0.005) { appear.value = 0; appear.velocity = 0; appear.start(); }   // the new content fades in
        kind = Levels.kind;
    }

    // Where the glass meets the bar, for the bar's bottom line.
    readonly property bool joined: loader.item !== null && !loader.item.pastDock
    readonly property bool upright: Place.upright
    readonly property real joinLeft: ((upright ? screen.height : screen.width) - Theme.levelWidth) / 2
    readonly property real joinRight: joinLeft + Theme.levelWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    Spring { id: reveal; target: popup.open ? 1 : 0 }
    Spring { id: appear; target: 1 }

    // Kept until the popup is gone, so that the number does not change on the way out.
    LazyLoader {
        id: backlight
        active: popup.kind === "brightness" && (popup.asked || reveal.value > 0.005)
        Backlight {}
    }

    LazyLoader {
        id: loader
        active: popup.open || reveal.value > 0.005

        PanelWindow {
            id: panel
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            readonly property real glassHeight: Math.max(0, Theme.levelHeight * reveal.value)
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)
            // Over a full screen window the bar is not there: it comes out of the edge.
            property bool overFullscreen: false
            // With the dock in sight on the bar's side it shows inside of it, apart (Pedro, 2026-12-23). Settled when it opens.
            property bool pastDock: false
            Component.onCompleted: {
                overFullscreen = (ToplevelManager.activeToplevel?.fullscreen ?? false)
                    && (Hyprland.monitorFor(popup.screen)?.activeWorkspace?.hasFullscreen ?? false);
                pastDock = !overFullscreen && Place.together && (Dock.out[popup.screen.name] ?? false);
            }

            visible: true
            color: "transparent"
            screen: popup.screen
            anchors { top: Place.bar === "top"; bottom: Place.bar === "bottom"; left: Place.bar === "left"; right: Place.bar === "right" }
            readonly property real from: overFullscreen ? 0 : pastDock ? Place.dockInset + Theme.dockFloat + Theme.dockHeight : Place.edge(screen)
            margins { top: from; bottom: from; left: from; right: from }   // only the one of its edge counts
            readonly property real length: Theme.levelWidth + 2 * margin
            readonly property real reach: Theme.levelHeight + margin + glass.offset   // also room for the spring, and see Bar
            implicitWidth: popup.upright ? reach : length
            readonly property bool detached: (Options.detachedMenus || pastDock) && !panel.overFullscreen
            implicitHeight: popup.upright ? length : reach
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-menu"   // looks like one, so it shares the blur rule
            mask: Region {}   // clicks go through

            MenuGlass {
                id: glass
                detached: panel.detached
                offset: panel.pastDock ? Theme.contextPadding : detached ? Options.menuOffset : 0
                anchors.fill: parent
                screen: panel.screen
                across: popup.joinLeft - panel.margin
                down: panel.from
                l: panel.margin
                r: l + Theme.levelWidth
                b: panel.glassHeight
                c: panel.corner
                optic: Options.levelOptic
                extent: Theme.levelHeight   // a control: thin glass, and its clear lens by its height
            }

            Item {
                id: area
                readonly property real depth: panel.glassHeight
                readonly property rect at: Place.box(Place.bar, panel.margin, glass.offset, Theme.levelWidth, panel.glassHeight, panel.width, panel.height)
                x: at.x; y: at.y; width: at.width; height: at.height
                clip: true

                Loader {
                    // Comes out with the glass.
                    readonly property rect at: Place.box(Place.bar, 16, area.depth - Theme.levelHeight, Theme.levelWidth - 32, Theme.levelHeight, area.width, area.height)
                    x: at.x; y: at.y; width: at.width; height: at.height
                    opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.6)) * Math.max(0, Math.min(1, appear.value))
                    sourceComponent: popup.kind === "microphone" ? microphone : popup.kind === "brightness" ? brightness
                        : popup.kind === "capslock" ? capslock : popup.kind === "layout" ? layout : volume
                }
            }
        }
    }

    Component {
        id: volume
        Level {
            upright: popup.upright
            readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
            value: audio?.volume ?? 0
            faded: audio?.muted ?? true
            icon: Icons.volume(value, faded)
        }
    }
    Component {
        id: brightness
        Level {
            upright: popup.upright
            value: backlight.item?.value ?? 0
            icon: Icons.brightness
        }
    }
    Component {
        id: microphone
        Item {
            PwObjectTracker { objects: [Pipewire.defaultAudioSource] }
            Notice {
                readonly property bool muted: Pipewire.defaultAudioSource?.audio?.muted ?? false
                icon: muted ? Icons.microphoneOff : Icons.microphone
                text: !Pipewire.defaultAudioSource ? "No microphone" : muted ? "Microphone off" : "Microphone on"
                faded: muted
            }
        }
    }
    Component {
        id: capslock
        Item {
            Notice {
                icon: Icons.capsLock
                text: Levels.capsLock ? "Caps Lock on" : "Caps Lock off"
                faded: !Levels.capsLock
            }
        }
    }

    Component {
        id: layout
        Item {
            Notice {
                icon: Icons.keyboard
                text: KeyLayout.nameOf(KeyLayout.index)
            }
        }
    }

    component Notice: Item {
        id: notice
        property string icon: ""
        property string text: ""
        property bool faded: false
        anchors.centerIn: parent
        // With an upright bar the sentence stands too, read from top to bottom, under its symbol
        readonly property real length: popup.upright ? parent.height : parent.width
        width: line.width
        height: line.height
        rotation: popup.upright ? 90 : 0
        // On and off come one over the other, after the words they share, and the symbol sinks a little when it goes off
        Spring { id: lit; target: notice.faded ? 0 : 1 }
        property string seen: ""
        property string former: ""
        property int kept: 0
        onTextChanged: {
            let same = 0;
            while (same < text.length && text[same] === seen[same]) same++;
            kept = same >= 8 ? same : 0;   // a few letters in common are chance
            former = seen;
            seen = text;
            if (former !== "") { turn.value = 0; turn.velocity = 0; turn.start(); }
        }
        Component.onCompleted: seen = text
        Spring { id: turn; target: 1 }
        Row {
            id: line
            spacing: 10
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                rotation: -notice.rotation
                path: notice.icon
                color: Qt.alpha(Theme.text, Theme.dimmed.a + (Theme.text.a - Theme.dimmed.a) * Math.max(0, Math.min(1, lit.value)))
                transform: Translate { y: 2 * (1 - lit.value) }
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: words.x + words.width
                height: words.height
                TextMetrics { id: start; font: words.font; text: notice.text.slice(0, notice.kept) }
                Label { visible: notice.kept > 0; text: start.text }
                Label {
                    id: words
                    x: notice.kept > 0 ? start.advanceWidth : 0
                    text: notice.text.slice(notice.kept)
                    width: Math.min(implicitWidth, notice.length - Theme.iconSize - line.spacing - x)
                    elide: Text.ElideRight
                    opacity: notice.former === "" ? 1 : Math.max(0, Math.min(1, 2 * turn.value - 1))
                }
                Label {
                    visible: turn.running && notice.former !== ""
                    x: words.x
                    text: notice.former.slice(notice.kept)
                    opacity: Math.max(0, 1 - 2 * turn.value)
                }
            }
        }
    }

    component Level: GridLayout {
        id: level
        property bool upright: false   // the number on top, and it fills from below
        property real value: 0
        property string icon: ""
        property bool faded: false
        columnSpacing: 10
        rowSpacing: 10
        flow: upright ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rows: upright ? 3 : 1
        columns: upright ? 1 : 3

        Spring { id: shown; target: level.value }
        Icon {
            path: level.icon
            color: level.faded ? Theme.dimmed : Theme.text
            Layout.row: level.upright ? 2 : 0
            Layout.column: 0
            Layout.preferredWidth: width
            Layout.preferredHeight: height
            Layout.alignment: Qt.AlignCenter
            Layout.bottomMargin: level.upright ? 14 : 0
        }
        Item {
            Layout.row: level.upright ? 1 : 0
            Layout.column: level.upright ? 0 : 1
            Layout.fillWidth: true
            Layout.fillHeight: level.upright
            implicitHeight: level.upright ? 0 : bar.implicitHeight
            Slider {
                id: bar
                anchors.centerIn: parent
                width: level.upright ? parent.height : parent.width
                rotation: level.upright ? -90 : 0
                value: shown.value
                active: !level.faded
            }
        }
        Counted {
            count: Math.round(level.value * 100)
            text: count
            color: Theme.dimmed
            toRight: !level.upright
            Layout.row: 0
            Layout.column: level.upright ? 0 : 2
            Layout.preferredWidth: level.upright ? implicitWidth : 26
            Layout.alignment: Qt.AlignCenter
            Layout.topMargin: level.upright ? 14 : 0
        }
    }
}
