import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common
import qs.menus
import qs.pieces

// The launcher, on one screen, and the clipboard history, which shares its field and glass. The middle of the bar turns into the field to write in, and what
// it finds flows down under it. Where the bar does not show (over a full screen window), the field is in the
// glass. Nothing exists while closed.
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
            // The apps lose no frames as they open (measured 2026-12-22), so they wait for the first one only.
            // Once ready it stays so, whatever it turns into.
            property bool ready: false
            readonly property bool able: Launch.mode === "apps" ? start.shown : start.ready
            onAbleChanged: if (able) ready = true
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            readonly property int gap: 8   // around the rows
            readonly property int arrowWidth: 24
            readonly property real fieldHeight: launcher.floating ? Theme.launcherField : 0
            // The rows of the apps: all of them, and as many in sight as fit (with the actions unfolded).
            readonly property real fullHeight: Launch.results.length * Theme.launcherRow + actionsHeight(Launch.unfolded)
            // With more than fit, most of a row says so, which the soft edge leaves half seen. A long menu of an app scrolls too: the glass never leaves its window or the screen.
            readonly property real room: Math.min(Theme.menuMaxHeight, screen.height - from - glass.offset - gap) - fieldHeight
                - gap - (launcher.floating ? 0 : gap) - (Launch.query === "" ? Theme.launcherRow : 0)
            readonly property real viewHeight: Math.min(fullHeight, (Theme.launcherAppRows + 0.7) * Theme.launcherRow + actionsHeight(Launch.unfolded), room)
            readonly property real listHeight: Launch.mode === "emoji" ? (emoji.item?.wanted ?? 0) + gap + (launcher.floating ? 0 : gap)
                : Launch.mode === "clipboard" ? (clips.item?.wanted ?? 0) + gap + (launcher.floating ? 0 : gap)
                : Launch.mode === "wallpapers" || Launch.results.length === 0 ? 0
                : viewHeight + gap + (launcher.floating ? 0 : gap) + (Launch.query === "" ? Theme.launcherRow : 0)   // the prefixes
            readonly property real glassHeight: Math.max(0, heightSpring.value * reveal.grown())
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)
            function rowTop(index) { return index * Theme.launcherRow + (Launch.unfolded >= 0 && Launch.unfolded < index ? actionsHeight(Launch.unfolded) : 0); }
            // The lines of an app's menu, and the room after them, which tells where it ends.
            readonly property int lineHeight: Theme.menuRowHeight
            readonly property int lineGap: gap
            readonly property int lineTop: gap / 2   // between the app and the first
            function actionsHeight(index) {
                const lines = index < 0 ? 0 : Launch.results[index]?.lines?.length ?? 0;
                return lines === 0 ? 0 : lineTop + lines * lineHeight + lineGap;
            }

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
                // drew at half the rate (measured 2026-12-21).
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
                    // the fade took 5 to 8 ms of the 8 there are, and it often fell to half the rate (2026-12-22).
                    layer.enabled: Launch.mode !== "apps" && reveal.value < 1

                    Loader {
                        active: launcher.floating
                        width: parent.width
                        height: Theme.launcherField
                        sourceComponent: LauncherField { swapped: launcher.swapped; picked: launcher.picked; turned: launcher.turned }
                    }

                    Item {
                        id: apps
                        anchors.fill: parent
                        opacity: Math.max(0, Math.min(1, 1 - 2 * Math.max(launcher.swapped, launcher.picked)))
                        visible: opacity > 0

                        Item {
                            id: viewport
                            x: panel.gap
                            // Over the bar, the rows glide to the place of the prefixes as these leave.
                            y: (launcher.floating ? panel.fieldHeight : panel.gap)
                                + (launcher.side === "bottom" ? ((Launch.query === "" ? 1 : 0) - told.value) * Theme.launcherRow : 0)
                            width: parent.width - 2 * panel.gap
                            height: panel.viewHeight
                            clip: true
                            layer.enabled: edges.active
                            layer.effect: edges.effect
                            ScrollEdges { id: edges; parent: viewport.parent; viewport: rows; over: mouse; out: 8; onTaken: scroll.stop() }

                            Rectangle {   // outside the ListView so its delegate culling cannot hide the highlight
                                visible: Launch.results.length > 0 && Launch.current?.kind !== "none"
                                y: place.value
                                width: viewport.width
                                height: Math.max(0, tall.value)
                                radius: Theme.tileRadius
                                color: Theme.highlight
                                QuickSpring {
                                    id: place; moves: true; quick: true
                                    // Keep the spring in viewport coordinates as the rows scroll past.
                                    target: (mouse.following && mouse.hoverRow?.index === Launch.selected
                                        ? mouse.hoverRow.y : panel.rowTop(Launch.selected))
                                        + (Launch.action >= 0 ? Theme.launcherRow + panel.lineTop + Launch.action * panel.lineHeight : 0)
                                        - (scroll.quick && scroll.running ? scroll.target : rows.contentY)   // it stays still, and the rows go under it
                                    // The row already moves with the wheel. Attach to it instead of chasing it.
                                    onTargetChanged: if (mouse.wheeling) snap()
                                }
                                QuickSpring {
                                    id: tall; moves: true; quick: true
                                    target: Launch.action >= 0 ? panel.lineHeight : Theme.launcherRow
                                }
                            }
                            // Only the rows in sight exist. The rest are reached by scrolling or with the keyboard.
                            ListView {
                                id: rows
                                anchors.fill: parent
                                model: Launch.results.length   // a number, so that the rows stay while typing
                                cacheBuffer: 0
                                boundsBehavior: Flickable.StopAtBounds
                                onMovementStarted: scroll.stop()
                                onContentYChanged: if (mouse.following && !scroll.running) Qt.callLater(mouse.followScroll)
                                delegate: Result {}
                            }
                        }

                        // Brings what the keyboard selected into view; the mouse does not, or the rows would run from it.
                        property bool byMouse: false
                        function reveal() {
                            if (byMouse) return;
                            mouse.following = false;
                            mouse.wheeling = false;
                            let start = panel.rowTop(Launch.selected);
                            let end = start + Theme.launcherRow + (Launch.unfolded === Launch.selected ? panel.actionsHeight(Launch.selected) : 0);
                            if (Launch.action >= 0) {
                                start += Theme.launcherRow + panel.lineTop + Launch.action * panel.lineHeight;
                                end = start + panel.lineHeight;
                            }
                            if (end - start > panel.viewHeight - 2 * edges.depth) end = start;   // it does not fit: from its start
                            start -= edges.depth;
                            end += edges.depth;
                            const now = scroll.running ? scroll.target : rows.contentY;
                            const to = Math.max(0, Math.min(panel.fullHeight - panel.viewHeight, start < now ? start : end > now + panel.viewHeight ? end - panel.viewHeight : now));
                            if (to === rows.contentY && !scroll.running) return;
                            if (!scroll.running) { scroll.value = rows.contentY; scroll.velocity = 0; }
                            scroll.quick = Launch.keyed;
                            scroll.target = to;
                            scroll.start();
                        }
                        QuickSpring {
                            id: scroll; moves: true
                            onValueChanged: if (running || value === target) rows.contentY = value
                        }
                        Connections {
                            target: Launch
                            function onSelectedChanged() { apps.reveal(); }
                            function onActionChanged() { apps.reveal(); }
                            function onUnfoldedChanged() { apps.reveal(); }
                            function onResultsChanged() {
                                if (Launch.refreshing) return;
                                mouse.following = false;
                                mouse.wheeling = false;
                                mouse.hoverRow = null;
                                scroll.stop();
                                rows.contentY = 0;
                            }
                        }

                        MouseArea {
                            id: mouse
                            anchors.fill: viewport
                            enabled: launcher.open && Launch.mode === "apps"
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            property point last: Qt.point(-1, -1)
                            property bool following: false
                            property bool wheeling: false
                            property bool onArrow: false
                            property Item hoverRow: null
                            function pick(x, y) {
                                const point = rows.contentItem.mapFromItem(mouse, x, y);
                                const row = rows.itemAt(point.x, point.y);
                                if (!row || row.index === undefined) return false;
                                const below = point.y - row.y - Theme.launcherRow;
                                apps.byMouse = true;
                                following = true;
                                hoverRow = row;
                                onArrow = below < 0 && point.x > rows.width - panel.arrowWidth - 8 && Launch.canUnfold(row.result);
                                Launch.select(row.index, below < 0 || row.index !== Launch.unfolded ? -1
                                    : Math.min(Math.floor((below - panel.lineTop) / panel.lineHeight), row.result.lines.length - 1));
                                apps.byMouse = false;
                                return true;
                            }
                            function followScroll() {
                                if (enabled && following && !scroll.running && last.x >= 0 && last.y >= 0 && last.y < height)
                                    pick(last.x, last.y);
                            }
                            onWheel: wheel => {
                                last = Qt.point(wheel.x, wheel.y);
                                following = true;
                                wheeling = true;
                                scroll.stop();
                                followScroll();
                                place.snap();
                                wheel.accepted = false;
                            }
                            // Ignore synthetic moves when the panel opens under a stationary pointer.
                            onPositionChanged: e => {
                                const now = Qt.point(e.x, e.y);
                                if (last.x >= 0 && (now.x !== last.x || now.y !== last.y)) {
                                    wheeling = false;
                                    pick(e.x, e.y);
                                }
                                last = now;
                            }
                            onExited: {
                                wheeling = false;
                                onArrow = false;
                                last = Qt.point(-1, -1);
                            }
                            onClicked: e => {
                                if (!pick(e.x, e.y)) return;
                                if (e.button === Qt.LeftButton && !onArrow) {
                                    Launch.choose((e.modifiers & Qt.ShiftModifier) !== 0, true);
                                    if (!Launch.open) second.restart();
                                    return;
                                }
                                if (Launch.canUnfold(Launch.current)) Cove.tap();
                                if (Launch.unfolded === Launch.selected) Launch.fold();
                                else Launch.unfold(true);
                            }
                        }
                    }

                    Row {   // what each first character finds; a click writes it
                        id: prefixes
                        readonly property real shown: Math.max(0, Math.min(1, launcher.side === "bottom" ? 2 * told.value - 1 : told.value)) * apps.opacity
                        Spring { id: told; target: Launch.query === "" ? 1 : 0; onTargetChanged: if (reveal.value < 0.005) snap() }
                        visible: shown > 0
                        opacity: shown
                        x: panel.gap
                        // Leaves with the edge of the glass, and is uncovered by it as it returns: never over the rows.
                        y: launcher.side === "bottom" ? parent.height - panel.gap - height
                            : Math.max(heightSpring.value - panel.gap - height, viewport.y + viewport.height)
                        height: Theme.launcherRow
                        // The first under the icons of the apps, the last up to the edge, and the same space between all
                        spacing: Math.max(0, (area.width - 2 * panel.gap - Array.from(children).reduce((sum, item) => sum + item.width, 0)) / (Launch.prefixes.length - 1))
                        Repeater {
                            model: Launch.prefixes
                            Item {
                                id: prefix
                                required property var modelData
                                width: 10 + content.width + 10
                                height: Theme.launcherRow
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.tileRadius
                                    color: Theme.highlight
                                    opacity: Math.max(0, Math.min(1, lit.value))
                                    Spring { id: lit; target: touch.containsMouse ? 1 : 0 }
                                }
                                Item {
                                    id: content
                                    anchors.centerIn: parent
                                    width: label.x + label.implicitWidth
                                    height: parent.height
                                    scale: touched.factor
                                    PressSpring { id: touched; held: touch.pressed; heldScale: Theme.menuPressScale }
                                    Rectangle {
                                        id: key
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 20
                                        height: 20
                                        radius: 6
                                        color: Theme.highlight
                                        Label { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: prefix.modelData.key }
                                    }
                                    Label {
                                        id: label
                                        x: Theme.launcherIndent - panel.gap - 10   // the first one under the names of the apps
                                        height: parent.height
                                        text: prefix.modelData.name
                                        color: Theme.dimmed
                                    }
                                }
                                MouseArea {
                                    id: touch
                                    anchors.fill: parent
                                    enabled: launcher.open && Launch.mode === "apps" && Launch.query === ""
                                    hoverEnabled: true
                                    onClicked: { Cove.tap(); Launch.type(prefix.modelData.key); }
                                }
                            }
                        }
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
            MouseArea {   // while it is open, a press anywhere else closes it; the right button goes on, to what has a menu there
                id: backdrop
                anchors.fill: parent
                enabled: contextMenu.open
                hoverEnabled: enabled
                acceptedButtons: Qt.AllButtons
                onPressed: e => { contextMenu.open = false; e.accepted = e.button !== Qt.RightButton; }
                onWheel: contextMenu.open = false
            }

            component Result: Item {
                id: row
                required property int index
                readonly property var result: Launch.results[index] ?? null
                readonly property bool unfolded: Launch.unfolded === index
                width: rows.width
                height: Theme.launcherRow + Math.max(0, fold.value)
                clip: fold.value > 0.5

                QuickSpring { id: chosen; quick: true; target: Launch.selected === row.index ? 1 : 0 }   // the box is on it
                Spring { id: fold; moves: true; target: row.unfolded ? panel.actionsHeight(row.index) : 0 }
                onResultChanged: fold.snap()   // another one, so nothing to fold

                Loader {
                    x: 8
                    y: (Theme.launcherRow - height) / 2
                    width: Theme.launcherIcon
                    height: Theme.launcherIcon
                    sourceComponent: (row.result?.icon ?? "") !== "" ? appIcon : glyph
                    Component { id: appIcon; AppIcon { source: row.result?.icon ?? "" } }
                    Component {
                        id: glyph
                        Item {
                            Icon { anchors.centerIn: parent; path: row.result?.glyph ?? ""; color: BarTone.lit(chosen.value) }
                        }
                    }
                }
                Label {
                    id: title
                    x: Theme.launcherIndent - panel.gap
                    width: Math.min(implicitWidth, row.width - x - 8 - (toggle.active ? toggle.width + 12 : 0) - (detail.visible ? 12 + Math.min(detail.implicitWidth, row.width * 0.4) : 0) - (slide.value - 8))
                    height: Theme.launcherRow
                    text: row.result?.title ?? ""
                    color: row.result?.kind === "none" ? Theme.dimmed : Theme.text
                    elide: Text.ElideRight
                }
                QuickSpring {   // the arrow pushes the text beside it, as the selection moves; 8 to its hover box
                    id: slide; moves: true; quick: true
                    target: 8 + (arrow.visible ? panel.arrowWidth + 4 : 0)
                }
                Label {
                    id: detail
                    visible: text !== ""
                    anchors { left: title.right; leftMargin: 12; right: parent.right; rightMargin: slide.value + (toggle.active ? toggle.width + 12 : 0) }
                    height: Theme.launcherRow
                    horizontalAlignment: Text.AlignRight
                    text: row.result?.detail ?? ""
                    color: BarTone.lit(chosen.value)
                    elide: row.result?.kind === "file" ? Text.ElideMiddle : Text.ElideRight
                }
                Loader {   // a setting that is on or off
                    id: toggle
                    active: !!row.result?.toggle
                    anchors { right: parent.right; rightMargin: 10 }
                    y: (Theme.launcherRow - height) / 2
                    sourceComponent: Switch { on: row.result?.toggle?.on() ?? false; activeColor: Theme.settingsAccent() }
                }
                Item {   // it has actions: clicked, they come out, as in the clipboard history
                    id: arrow
                    visible: Launch.selected === row.index && Launch.canUnfold(row.result)
                    readonly property bool hovered: mouse.onArrow && Launch.selected === row.index
                    anchors { right: parent.right; rightMargin: 4 }
                    width: panel.arrowWidth
                    height: Theme.launcherRow
                    Rectangle {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        radius: 7
                        color: Theme.highlight
                        opacity: Math.max(0, Math.min(1, glow.value))
                        Spring { id: glow; target: arrow.hovered ? 1 : 0 }
                    }
                    Label {
                        anchors.centerIn: parent
                        text: "›"
                        color: BarTone.lit(glow.value)
                        rotation: turn.value
                        scale: push.factor
                        Spring { id: turn; moves: true; target: row.unfolded ? 90 : 0 }
                        PressSpring { id: push; held: arrow.hovered && mouse.pressed; contentSize: Theme.smallIconSize }
                    }
                }
                Repeater {
                    model: opened ? row.result?.lines ?? [] : []
                    readonly property bool opened: fold.value > 0.5 || row.unfolded
                    Item {
                        id: line
                        required property var modelData
                        required property int index
                        // How much of its line is uncovered: it comes in with the room for it, never cut in half.
                        readonly property real out: Math.max(0, Math.min(1, (fold.value - panel.lineTop) / panel.lineHeight - index))
                        x: title.x
                        y: Theme.launcherRow + panel.lineTop + (index - 0.5 * (1 - out)) * panel.lineHeight
                        width: row.width - x - 8
                        height: panel.lineHeight
                        opacity: out * out
                        Label {
                            width: parent.width - (where.text === "" ? 0 : where.width + 12)
                            height: parent.height
                            text: line.modelData.title
                            elide: Text.ElideRight
                        }
                        Label {   // of a window
                            id: where
                            anchors.right: parent.right
                            width: Math.min(implicitWidth, parent.width * 0.4)
                            height: parent.height
                            text: line.modelData.detail ?? ""
                            color: Theme.dimmed
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
