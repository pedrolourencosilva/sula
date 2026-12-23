import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.common

// What shows when a key changes the volume, the microphone, the brightness, Caps Lock or the keyboard's layout: glass that
// flows down from the middle of the bar. Nothing exists while closed.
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
    readonly property bool joined: loader.item !== null
    readonly property real joinLeft: (screen.width - Theme.levelWidth) / 2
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
            Component.onCompleted: overFullscreen = (ToplevelManager.activeToplevel?.fullscreen ?? false)
                && (Hyprland.monitorFor(popup.screen)?.activeWorkspace?.hasFullscreen ?? false)

            visible: true
            color: "transparent"
            screen: popup.screen
            anchors.top: true
            implicitWidth: Theme.levelWidth + 2 * margin
            readonly property bool detached: Options.detachedMenus && !panel.overFullscreen
            implicitHeight: Theme.levelHeight + margin + glass.offset   // also room for the spring, and see Bar
            exclusionMode: overFullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-menu"   // looks like one, so it shares the blur rule
            mask: Region {}   // clicks go through

            MenuGlass {
                id: glass
                detached: panel.detached
                anchors.fill: parent
                screen: panel.screen
                across: (panel.screen.width - panel.width) / 2
                down: panel.overFullscreen ? 0 : Theme.barHeight
                l: panel.margin
                r: l + Theme.levelWidth
                b: panel.glassHeight
                c: panel.corner
                optic: Options.levelOptic
                extent: Theme.levelHeight   // a control: thin glass, and its clear lens by its height
            }

            Item {
                x: panel.margin
                y: glass.offset
                width: Theme.levelWidth
                height: panel.glassHeight
                clip: true

                Loader {
                    // Comes down with the glass.
                    anchors { left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16; bottom: parent.bottom }
                    height: Theme.levelHeight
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
            readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
            value: audio?.volume ?? 0
            faded: audio?.muted ?? true
            icon: Icons.volume(value, faded)
        }
    }
    Component {
        id: brightness
        Level {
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

    component Notice: Row {
        id: notice
        property string icon: ""
        property string text: ""
        property bool faded: false
        anchors.centerIn: parent
        spacing: 10
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            path: notice.icon
            color: notice.faded ? Theme.dimmed : Theme.text
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: notice.text
            width: Math.min(implicitWidth, notice.parent.width - Theme.iconSize - notice.spacing)
            elide: Text.ElideRight
        }
    }

    component Level: RowLayout {
        id: level
        property real value: 0
        property string icon: ""
        property bool faded: false
        spacing: 10

        Spring { id: shown; target: level.value }
        Icon {
            path: level.icon
            color: level.faded ? Theme.dimmed : Theme.text
            Layout.preferredWidth: width
            Layout.preferredHeight: height
        }
        Slider {
            Layout.fillWidth: true
            value: shown.value
            active: !level.faded
        }
        Counted {
            count: Math.round(level.value * 100)
            text: count
            color: Theme.dimmed
            toRight: true
            Layout.preferredWidth: 26
        }
    }
}
