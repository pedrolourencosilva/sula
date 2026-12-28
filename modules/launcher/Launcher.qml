import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.common.state

// The launcher, on one screen, and the clipboard history and the emoji, which share its field and glass. The middle of the bar
// turns into the field to write in, and what it finds flows down under it. Where the bar does not show (over a full screen
// window), the field is in the glass. Nothing exists while closed.
Scope {
    id: launcher
    required property var screen
    property var window: null   // the bar of this screen, if it has one

    property bool open: false
    property bool floating: false   // there is no bar to write in
    readonly property real shown: reveal.value   // how far it is open
    readonly property bool loose: floating && Place.upright   // an upright bar has no room to write: the glass is in the middle of the screen
    readonly property string side: floating ? "top" : Place.bar
    readonly property bool writing: open && !floating   // the bar takes the keyboard
    Connections {
        target: Launch
        function onScreenNameChanged() {
            const now = Launch.screenName === launcher.screen.name;
            if (now) launcher.floating = launcher.window === null || Place.upright || Notices.fullscreenOn(launcher.screen);
            launcher.open = now;
        }
    }

    // Where the glass meets the bar, for the bar's bottom line.
    readonly property bool joined: loader.item !== null && !floating && loader.item.glassHeight > 0
    readonly property real joinLeft: (screen.width - Theme.launcherWidth) / 2
    readonly property real joinRight: joinLeft + Theme.launcherWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    // Moves only once the window can follow, as the menus do (GlassReady).
    Spring { id: reveal; target: launcher.open && (loader.item?.ready ?? false) ? 1 : 0 }

    readonly property bool away: !open && loader.item === null && reveal.value <= 0.005
    onAwayChanged: if (away) Launch.left()

    // The second click of a double click comes as it closes: it stays here, and not on the window behind.
    Timer { id: second; interval: Application.styleHints.mouseDoubleClickInterval }

    // From the launcher (0) to the clipboard history (1).
    readonly property real swapped: swap.value
    Spring {
        id: swap
        target: Launch.mode === "clipboard" ? 1 : 0
        onTargetChanged: if (reveal.value < 0.005) snap()
    }

    // And to the emoji.
    readonly property real picked: pick.value
    Spring {
        id: pick
        target: Launch.mode === "emoji" ? 1 : 0
        onTargetChanged: if (reveal.value < 0.005) snap()
    }

    // And to the shortcuts.
    readonly property real listed: list.value
    Spring {
        id: list
        target: Launch.mode === "shortcuts" ? 1 : 0
        onTargetChanged: if (reveal.value < 0.005) snap()
    }

    // And from either to the wallpaper picker, which has a strip of its own under the bar.
    readonly property var strip: wallpaperStrip
    readonly property real turned: turn.value
    Spring {
        id: turn
        target: Launch.mode === "wallpapers" ? 1 : 0
        onTargetChanged: if (reveal.value < 0.005) snap()
    }
    WallpaperStrip { id: wallpaperStrip; launcher: launcher }

    LazyLoader {
        id: loader
        active: launcher.open || reveal.value > 0.005 || second.running

        PanelWindow {
            id: panel
            // The apps lose no frames as they open (measured), so they wait for the first one only.
            // Once ready it stays so, whatever it turns into.
            property bool ready: false
            readonly property bool able: Launch.mode === "apps" ? start.shown : start.ready
            onAbleChanged: if (able) ready = true
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            readonly property int gap: 8   // around the rows
            readonly property real fieldHeight: launcher.floating ? Theme.launcherField : 0
            // For the rows of the apps: the glass never leaves its window or the screen.
            readonly property real room: Math.min(Theme.menuMaxHeight, screen.height - from - glass.offset - gap) - fieldHeight
                - around - (Launch.query === "" ? Theme.launcherRow : 0)
            readonly property real around: gap + (launcher.floating ? 0 : gap)
            readonly property real listHeight: Launch.mode === "emoji" ? (emoji.item?.wanted ?? 0) + around
                : Launch.mode === "clipboard" ? (clips.item?.wanted ?? 0) + around
                : Launch.mode === "shortcuts" ? (shortcuts.item?.wanted ?? 0) + around
                : Launch.mode === "wallpapers" || Launch.results.length === 0 ? 0
                : apps.viewHeight + around + (Launch.query === "" ? Theme.launcherRow : 0)   // the prefixes
            readonly property real glassHeight: Math.max(0, heightSpring.value * reveal.grown())
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)

            Spring {
                id: heightSpring; moves: true
                target: panel.fieldHeight + panel.listHeight
                onTargetChanged: if (reveal.value < 0.1) snap()
            }

            visible: true
            color: "transparent"
            screen: launcher.screen
            anchors { top: launcher.side === "top"; bottom: launcher.side === "bottom" }
            readonly property real from: launcher.loose ? Math.max(0, Math.round((screen.height - Theme.launcherField - Theme.launcherAppRows * Theme.launcherRow) / 2) - margin)
                : launcher.floating ? 0 : Place.edge(screen)
            margins { top: from; bottom: from }
            implicitWidth: Theme.launcherWidth + 2 * margin
            readonly property bool detached: launcher.loose || Options.detachedMenus && !launcher.floating
            implicitHeight: Theme.menuMaxHeight + margin + glass.offset
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-menu"   // looks like one, so it shares the blur rule
            // Only after the first frame, as the menus (see MenuHost).
            WlrLayershell.keyboardFocus: launcher.open && launcher.floating && ready ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: second.running ? whole : area }
            Item {   // the glass as it was when open
                id: whole
                x: area.x
                y: launcher.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                width: area.width
                height: panel.fieldHeight + panel.listHeight
            }

            HyprlandFocusGrab {
                id: grab
                // Hyprland gives the keyboard to any of them, so it starts with only the one that is
                // written in. The others can be clicked.
                property bool settled: false
                readonly property var writer: launcher.floating ? panel : launcher.window
                windows: settled ? [writer, ...[panel, ...Menus.bars, contextMenu, wallpaperStrip.panel].filter(w => w && w !== writer)] : [writer]
                onActiveChanged: { settled = false; if (active) settle.restart(); }
                Component.onCompleted: if (active) settle.restart()
                // A new grab, which starts again with only the writer, gives the keyboard back.
                property bool retaking: false
                // Floating, only near the end of the reveal: taken while the glass moves, Hyprland
                // drew at half the rate (measured).
                active: launcher.open && !retaking && (reveal.value > 0.9 || !launcher.floating)
                // Opened over a menu, its window ends this grab when it goes, some 0.4 s later: it is taken once more.
                property bool firm: !Launch.over
                onCleared: {
                    if (!launcher.open || retaking) return;
                    if (firm) { Launch.close(); return; }
                    firm = true;   // only once
                    retaking = true;
                    retake.restart();
                }
            }
            Timer { id: settle; interval: 100; onTriggered: { grab.settled = true; } }
            Timer { interval: 700; running: launcher.open && Launch.over; onTriggered: grab.firm = true }
            Timer { id: retake; interval: 60; onTriggered: grab.retaking = false }
            Connections {
                target: Launch
                function onKeyboardLost() { if (launcher.open && grab.settled) { grab.retaking = true; retake.restart(); } }
            }

            ClickGuard {}
            GlassReady { id: start; plate: glass }
            MenuGlass {
                id: glass
                side: launcher.side
                detached: panel.detached
                offset: launcher.loose ? panel.margin : detached ? Options.menuOffset : 0
                high: true
                anchors.fill: parent
                screen: panel.screen
                across: (panel.screen.width - panel.width) / 2
                down: panel.from
                l: panel.margin
                r: l + Theme.launcherWidth
                b: panel.glassHeight
                c: panel.corner
                opacity: Math.max(0, Math.min(1, 1 - launcher.turned)) * reveal.veil()   // the strip has its own
            }

            Item {
                id: area
                y: launcher.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                x: panel.margin
                width: Theme.launcherWidth
                height: panel.glassHeight
                clip: true

                Item {
                    y: launcher.side === "bottom" ? parent.height - height : 0   // over the bar, uncovered from it
                    width: parent.width
                    height: panel.fieldHeight + panel.listHeight
                    opacity: Math.max(Launch.mode === "apps" ? 0 : start.unseen, Math.min(1, reveal.value * 1.6 - 0.6))
                    // The history is drawn once and moves as a picture. Drawing its rows again at every frame of
                    // the fade took 5 to 8 ms of the 8 there are, and it often fell to half the rate.
                    layer.enabled: Launch.mode !== "apps" && reveal.value < 1

                    Loader {
                        active: launcher.floating
                        width: parent.width
                        height: Theme.launcherField
                        sourceComponent: LauncherField { swapped: launcher.swapped; picked: launcher.picked; listed: launcher.listed; turned: launcher.turned }
                    }

                    ResultList {
                        id: apps
                        anchors.fill: parent
                        active: launcher.open && Launch.mode === "apps"
                        opacity: Math.max(0, Math.min(1, 1 - 2 * Math.max(launcher.swapped, launcher.picked, launcher.listed)))
                        visible: opacity > 0
                        gap: panel.gap
                        room: panel.room
                        // Over the bar, the rows glide to the place of the prefixes as these leave.
                        rowsTop: (launcher.floating ? panel.fieldHeight : panel.gap)
                            + (launcher.side === "bottom" ? ((Launch.query === "" ? 1 : 0) - prefixes.told) * Theme.launcherRow : 0)
                        onOpened: second.restart()
                    }

                    Prefixes {
                        id: prefixes
                        active: apps.active
                        seen: apps.opacity
                        still: reveal.value < 0.005
                        below: launcher.side === "bottom"
                        gap: panel.gap
                        room: area.width - 2 * panel.gap
                        x: panel.gap
                        // Leaves with the edge of the glass, and is uncovered by it as it returns: never over the rows.
                        y: below ? parent.height - panel.gap - height : Math.max(heightSpring.value - panel.gap - height, apps.rowsBottom)
                    }

                    Loader {
                        id: emoji
                        active: Launch.mode === "emoji" || launcher.picked > 0.005
                        x: panel.gap
                        y: launcher.floating ? panel.fieldHeight : panel.gap
                        width: parent.width - 2 * panel.gap
                        opacity: Math.max(0, Math.min(1, 2 * launcher.picked - 1))
                        sourceComponent: EmojiGrid {
                            onMenuWanted: (entry, x, y) => contextMenu.next(() => {
                                const letters = { "": Emoji.shown(entry) };
                                if (entry.tone) for (const name in Emoji.tones) letters[name] = Emoji.toned(entry, Emoji.tones[name]);
                                contextMenu.entry = entry;
                                contextMenu.title = entry.name;
                                contextMenu.letters = letters;
                                contextMenu.commands = ["Paste"];
                                contextMenu.strip = entry.tone ? Object.keys(Emoji.tones) : [];
                                contextMenu.marked = Emoji.toneOf(entry);
                                contextMenu.show(x + panel.margin + panel.gap, y + emoji.y + emoji.parent.y + area.y);
                            })
                        }
                    }

                    Loader {
                        id: shortcuts
                        active: Launch.mode === "shortcuts" || launcher.listed > 0.005
                        x: panel.gap
                        y: launcher.floating ? panel.fieldHeight : panel.gap
                        width: parent.width - 2 * panel.gap
                        opacity: Math.max(0, Math.min(1, 2 * launcher.listed - 1))
                        sourceComponent: ShortcutSheet { room: panel.room }
                    }

                    Loader {
                        id: clips
                        active: Launch.mode === "clipboard" || launcher.swapped > 0.005
                        x: panel.gap
                        y: launcher.floating ? panel.fieldHeight : panel.gap
                        width: parent.width - 2 * panel.gap
                        opacity: Math.max(0, Math.min(1, 2 * launcher.swapped - 1))
                        sourceComponent: ClipboardList {
                            onMenuWanted: (entry, x, y) => contextMenu.next(() => {
                                contextMenu.entry = entry;
                                contextMenu.title = "";
                                contextMenu.letters = {};
                                contextMenu.strip = [];
                                contextMenu.commands = ["Paste", entry.pinned ? "Unpin" : "Pin", "Delete"];
                                contextMenu.show(x + panel.margin + panel.gap, y + clips.y + clips.parent.y + area.y);
                            })
                        }
                    }
                }
            }

            ContextMenu {   // of an entry of the clipboard history, or of an emoji, with its skin tones
                id: contextMenu
                property var entry: null
                area: backdrop
                symbols: ({ "Paste": Icons.clipboard })
                notes: ({ "Paste": "Shift + Enter" })
                onOpenChanged: { if (open) Launch.menu = contextMenu; else if (Launch.menu === contextMenu) Launch.menu = null; }
                Component.onDestruction: if (Launch.menu === contextMenu) Launch.menu = null
                origin: Qt.point((panel.screen.width - panel.width) / 2, launcher.side === "bottom" ? panel.screen.height - panel.from - panel.height : panel.from)
                onChosen: command => {
                    if (command === "Paste") (Launch.mode === "emoji" ? Emoji.chooseItem(entry, true) : Clipboard.chooseEntry(entry, true));
                    else if (Launch.mode === "emoji") Emoji.setTone(entry, command);
                    else if (command === "Delete") Clipboard.remove(entry);
                    else Clipboard.pin(entry);
                }
            }
            Connections {
                target: launcher
                function onOpenChanged() { contextMenu.open = false; }
            }
            Connections {
                target: Launch.source
                function onQueryChanged() { contextMenu.open = false; }
            }
            ContextCatcher { id: backdrop; menu: contextMenu }
        }
    }
}
