import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.common.options
import qs.pieces
import qs.common.state

// The wallpaper picker of one screen: a strip of images that comes down from the bar, with the
// middle one larger. What is written goes in the launcher's field. Nothing exists while closed,
// and only the images in sight while open.
Scope {
    id: strip
    required property var launcher

    readonly property bool open: launcher.open && Launch.mode === "wallpapers"
    readonly property real shown: reveal.value
    readonly property var panel: loader.item

    // Where it meets the bar: all along
    readonly property bool joined: loader.item !== null && !launcher.floating && loader.item.glassHeight > 0
    readonly property real joinLeft: 0
    readonly property real joinRight: launcher.screen.width
    readonly property real joinCorner: 0

    OpenSpring { id: reveal; target: strip.open && (loader.item?.ready ?? false) ? 1 : 0 }   // see GlassReady

    LazyLoader {
        id: loader
        active: strip.open || reveal.value > 0.005

        PanelWindow {
            id: panel
            readonly property bool ready: start.ready
            readonly property real fieldHeight: strip.launcher.floating ? Theme.launcherField : 0
            readonly property real full: fieldHeight + Theme.stripPadding + Theme.stripImage * Theme.stripZoom * 9 / 16 + Theme.stripName
            readonly property real glassHeight: Math.max(0, full * reveal.grown())

            visible: true
            color: "transparent"
            screen: strip.launcher.screen
            // With an upright bar it is loose in the middle, with the field in it, beside the bar
            readonly property bool loose: strip.launcher.loose
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop
            readonly property real from: loose ? Math.max(0, Math.round((screen.height - full) / 2) - margin) : strip.launcher.floating ? 0 : Place.edge(screen)
            readonly property real aside: loose ? Place.edge(screen) : 0
            anchors { top: strip.launcher.side === "top"; bottom: strip.launcher.side === "bottom"; left: true; right: true }
            margins { top: from; bottom: from }
            readonly property real leftGap: loose ? Theme.menuRadius + (Place.bar === "left" ? aside : 0) : 0
            readonly property real rightGap: loose ? Theme.menuRadius + (Place.bar === "right" ? aside : 0) : 0
            readonly property bool detached: loose || Options.detachedMenus && !strip.launcher.floating
            implicitHeight: full + Theme.shadowReach + Theme.shadowDrop + glass.offset
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-menu"   // looks like one, so it shares the blur rule
            mask: Region { item: area }
            ClickGuard {}
            GlassReady { id: start; plate: glass }
            Component.onDestruction: Wallpapers.forget()

            // Where the strip is: the number of the image in the middle, as the chosen one plus `slide`,
            // a spring that always settles at 0. (A spring aimed at the number itself stopped early
            // far down the list: Spring ends within a margin that grows with its target, up to a whole
            // image at the end of 500, so there the strip jumped instead of sliding.)
            Spring { id: slide; moves: true; target: 0 }
            readonly property real place: Wallpapers.selected + slide.value
            property int chosen: 0
            Connections {
                target: Wallpapers
                function onSelectedChanged() {   // the same place on screen, then it slides to the new one
                    slide.value += panel.chosen - Wallpapers.selected;
                    panel.chosen = Wallpapers.selected;
                    slide.start();
                }
            }
            Component.onCompleted: {
                chosen = Wallpapers.selected;
                gather();
            }
            readonly property int middle: Math.round(place)
            readonly property real step: Theme.stripImage + Theme.stripGap
            readonly property int around: Math.ceil(width / 2 / step) + 1
            onMiddleChanged: gather()
            onAroundChanged: gather()

            // The images that show, with those that no longer match on their way out.
            property var kept: []
            function inSight(index) { return index >= middle - around && index <= middle + around; }
            function gather() {
                const all = Wallpapers.results;
                const stay = kept.filter(e => { const i = all.indexOf(e); return i < 0 || inSight(i); });
                const fresh = all.slice(Math.max(0, middle - around), middle + around + 1).filter(e => !stay.includes(e));
                if (fresh.length > 0 || stay.length !== kept.length) kept = [...stay, ...fresh];
            }
            // Dragging
            property bool dragging: false
            property real dragX: 0
            property real flick: 0      // images a second
            property double lastMove: 0
            function scrollTo(pos) {
                const clamped = Math.max(0, Math.min(Math.max(0, Wallpapers.results.length - 1), pos));
                const near = Math.round(clamped);
                Wallpapers.selected = near;   // slides by the difference, so nothing moves yet
                slide.value = clamped - near;
            }
            function grab(x) {
                dragging = true;
                dragX = x;
                flick = 0;
                lastMove = Date.now();
                slide.stop();
                slide.velocity = 0;
            }
            function follow(x) {
                const now = Date.now();
                const seconds = Math.max(0.001, (now - lastMove) / 1000);
                flick = 0.6 * flick + 0.4 * (dragX - x) / step / seconds;
                lastMove = now;
                const pos = place + (dragX - x) / step;
                dragX = x;
                scrollTo(pos);
            }
            function release() {
                if (!dragging) return;
                dragging = false;
                const speed = Date.now() - lastMove > 80 ? 0 : Math.max(-30, Math.min(30, flick));   // held still: no flick
                const end = Math.max(0, Math.min(Math.max(0, Wallpapers.results.length - 1), Math.round(place + speed * 0.2)));
                Wallpapers.selected = end;
                slide.velocity = speed;
                slide.start();
            }

            signal jumped(real by)
            Connections {
                target: Wallpapers
                function onResultsChanged() {   // the strip goes there at once, and each image moves to its new place
                    const was = panel.place;
                    slide.snap();
                    panel.jumped(Wallpapers.selected - was);
                    panel.gather();
                }
            }

            MenuGlass {
                id: glass
                side: strip.launcher.side
                detached: panel.detached
                offset: panel.loose ? panel.margin : detached ? Options.menuOffset : 0
                high: true
                anchors.fill: parent
                screen: panel.screen
                down: panel.from
                l: detached ? panel.leftGap : -2   // the joined strip has its sides out of the screen
                r: detached ? panel.width - panel.rightGap : panel.width + 2
                b: panel.glassHeight
                opacity: reveal.veil()
                c: detached ? Math.min(Theme.menuRadius, b / 2) : 0
            }

            Item {
                id: area
                y: strip.launcher.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                x: panel.leftGap
                width: parent.width - panel.leftGap - panel.rightGap
                height: panel.glassHeight
                clip: true
                opacity: reveal.veil()

                Item {
                    y: strip.launcher.side === "bottom" ? 0 : parent.height - height   // comes out with the glass
                    x: -panel.leftGap
                    width: panel.width
                    height: panel.full

                    Repeater {
                        model: ScriptModel { values: panel.kept; objectProp: "key" }
                        Picture {}
                    }

                    Label {   // the name of the one in the middle
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: Math.min(implicitWidth, parent.width - 64)
                        height: Theme.stripName
                        elide: Text.ElideMiddle
                        text: Wallpapers.current?.name ?? ""
                        color: Theme.dimmed
                    }
                    Column {
                        visible: Wallpapers.results.length === 0
                        anchors.centerIn: parent
                        spacing: Theme.contextGap
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Wallpapers.entries.length > 0 ? "No results" : "No images in " + Wallpapers.folder
                            color: Theme.dimmed
                        }
                        Item {   // the way out, also with Enter
                            id: choice
                            visible: Wallpapers.bare
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: words.implicitWidth + 2 * Theme.settingsInset
                            height: Theme.settingsAction
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.tileRadius
                                color: Theme.highlight
                                opacity: (0.6 + 0.4 * lit.value) * push.shade
                                scale: push.factor
                                QuickSpring { id: lit; quick: true; target: touch.containsMouse ? 1 : 0 }
                                PressSpring { id: push; held: touch.pressed; contentSize: choice.width }
                            }
                            Label { id: words; anchors.centerIn: parent; text: "Choose folder…"; font.weight: Theme.strongWeight }
                            MouseArea { id: touch; anchors.fill: parent; enabled: strip.open; hoverEnabled: true; onClicked: Wallpapers.chooseFolder() }
                        }
                    }

                    // Dragging: the strip follows the pointer; on release the speed carries it on and it
                    // settles on the spring. A click that does not move still reaches the image.
                    DragHandler {
                        id: drag
                        target: null
                        yAxis.enabled: false
                        enabled: strip.open
                        onActiveChanged: active ? panel.grab(centroid.scenePosition.x) : panel.release()
                        onCentroidChanged: if (active) panel.follow(centroid.scenePosition.x)
                    }

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        enabled: strip.open
                        property int turned: 0
                        onWheel: e => {   // touchpads send many small steps
                            const delta = Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y) ? e.angleDelta.x : e.angleDelta.y;
                            if (delta * turned < 0) turned = 0;   // a turn back does not first pay off the other way
                            turned += delta;
                            const steps = Math.trunc(turned / 120);
                            turned -= steps * 120;
                            Wallpapers.move(-steps);
                        }
                    }
                }
            }

            component Picture: Item {
                id: picture
                required property var modelData
                readonly property var entry: modelData
                readonly property int index: Wallpapers.results.indexOf(entry)   // -1: on its way out

                // Its place in the list plus `glide`, which settles at 0 (see `slide`)
                property int last: 0
                Spring { id: glide; moves: true; target: 0 }
                readonly property real at: last + glide.value
                onIndexChanged: if (index >= 0) { glide.value += last - index; last = index; glide.start(); }
                Component.onCompleted: { last = index; Qt.callLater(() => born = true); }
                Connections { target: panel; function onJumped(by) { glide.value += by; glide.start(); } }

                property bool born: false
                Spring { id: size; target: picture.born && picture.index >= 0 ? 1 : 0; onRunningChanged: if (!running && picture.born && picture.index < 0) Qt.callLater(picture.leave) }
                function leave() { if (index < 0) panel.kept = panel.kept.filter(e => e !== entry); }

                readonly property real from: at - panel.place   // how far from the middle
                readonly property real near: Math.max(0, 1 - Math.abs(from))
                width: Math.round(Theme.stripImage * Theme.stripZoom)   // as large as it gets, to be sharp there too
                height: Math.round(width * 9 / 16)
                x: panel.width / 2 + from * panel.step + Math.max(-1, Math.min(1, from)) * Theme.stripImage * (Theme.stripZoom - 1) / 2 - width / 2
                y: panel.fieldHeight + Theme.stripPadding
                z: near
                scale: (1 + (Theme.stripZoom - 1) * near) / Theme.stripZoom * (0.9 + 0.1 * size.still(1))
                opacity: Math.max(0, Math.min(1, size.value)) * (0.75 + 0.25 * near)

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.tileRadius
                    color: Theme.highlight

                    Image {
                        id: image
                        readonly property bool made: Wallpapers.small[picture.entry.key] === true
                        property bool waited: false
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(Theme.stripSmall, Theme.stripSmall * 9 / 16)
                        opacity: Math.max(0, Math.min(1, seen.value))
                        Spring { id: seen; target: image.status === Image.Ready ? 1 : 0 }
                        Component.onCompleted: if (made) load(Wallpapers.smallPath(picture.entry.key))
                        function load(path) { source = "file://" + path.split("/").map(encodeURIComponent).join("/"); }

                        // With no small image yet, it is made from the whole one: only once the strip
                        // has stopped, and Qt reads them one at a time.
                        Timer {
                            running: !image.made && image.source.toString() === "" && !slide.running && !panel.dragging
                            interval: 200
                            onTriggered: { image.waited = true; image.load(picture.entry.path); }
                        }
                        onStatusChanged: {
                            if (status !== Image.Ready || made || !waited) return;
                            const key = picture.entry.key;
                            image.grabToImage(result => { if (result.saveToFile(Wallpapers.smallPath(key))) Wallpapers.small[key] = true; },
                                Qt.size(Theme.stripSmall / panel.devicePixelRatio, Theme.stripSmall * 9 / 16 / panel.devicePixelRatio));
                        }
                    }
                }
                Rectangle {   // the one in the middle
                    anchors { fill: parent; margins: -3 }
                    radius: Theme.tileRadius + 3
                    color: "transparent"
                    opacity: picture.near
                    border { width: 2; color: Theme.text }
                }
                TapHandler {
                    onTapped: {
                        if (!strip.open || picture.index < 0) return;
                        Wallpapers.selected = picture.index;
                        Wallpapers.choose(Screen.name);
                    }
                }
            }
        }
    }
}
