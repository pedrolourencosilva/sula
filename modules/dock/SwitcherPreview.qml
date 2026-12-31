import QtQuick
import Quickshell.Widgets
import qs.common
import qs.common.state
import qs.pieces

// the windows of the chosen app in small, over its icon in the switcher, after fSwitcher: the chosen one large,
// the others half as large beside it. Each is captured once (WindowPicture), when its app is first chosen with the switcher drawn, the chosen one first:
// a quick tap captures nothing. The pictures stay until the switcher closes: going back to a window is at once. The switcher never waits for them.
// From a window to the next there is no motion, they change in one frame (Pedro: people want it fast, not to watch it), and the next one is captured ahead.
// Only opening and closing have the usual spring.
Item {
    id: preview
    required property real room      // free height over the switcher
    required property real middle    // of the chosen icon, in here
    required property real leftmost
    required property real rightmost
    required property var screen
    required property point origin   // of this item on the screen
    property Item behind: null       // what is behind, for the glass (Underneath, of the switcher's own)
    property rect behindPart
    property Item paper: null        // and the wallpaper
    signal picked

    readonly property int maxWidth: Theme.previewWidth
    readonly property int maxHeight: Theme.previewHeight
    readonly property int minHeight: Theme.previewLeast
    readonly property int frame: Theme.previewFrame
    readonly property int gap: Theme.previewGap
    readonly property int most: 4          // windows of one app at a time
    readonly property int settle: Theme.previewWait
    readonly property real unseen: 0.0015  // as GlassReady: what is not drawn takes no picture

    readonly property bool on: Switcher.shown && Switcher.open && room >= minHeight
    readonly property var chosen: shots.count > 0 ? shots.itemAt(Switcher.selected) : null

    // The window whose previews are up: the chosen one, once its picture is here. Until then the one before stays, but not for long:
    // it would be the wrong window
    property int showing: -1
    readonly property bool ready: chosen !== null && chosen.taken
    function turn() { if (ready) showing = Switcher.selected; }
    onReadyChanged: turn()
    onChosenChanged: turn()
    Timer { interval: 200; running: preview.on && !preview.ready; onTriggered: preview.showing = -1 }
    Connections { target: Switcher; function onWindowsChanged() { preview.showing = -1; } }
    OpenSpring { id: opened; target: preview.on && preview.showing >= 0 ? 1 : 0 }

    // Where each window of the chosen app goes: { index: rect }, the bottoms in line
    readonly property var places: {
        const app = Switcher.apps.find(a => showing >= a.first && showing < a.first + a.count);
        if (!app) return ({});
        const first = Math.max(app.first, Math.min(showing - 1, app.first + app.count - most));
        const last = Math.min(app.first + app.count, first + most);
        const sizes = [];
        let total = -gap;
        for (let i = first; i < last; i++) {
            const shot = shots.count > i ? shots.itemAt(i) : null, full = shot?.full ?? Qt.size(16, 10), part = i === showing ? 1 : 0.5;
            const fit = Math.min(1, maxWidth * part / full.width, (Math.min(maxHeight, room) * part - 2 * frame) / full.height);
            sizes.push(Qt.size(Math.round(full.width * fit) + 2 * frame, Math.round(full.height * fit) + 2 * frame));
            total += sizes[sizes.length - 1].width + gap;
        }
        const less = Math.min(1, (rightmost - leftmost) / total);
        let x = Math.round(Math.max(leftmost, Math.min(rightmost - total * less, middle - total * less / 2)));
        const found = {};
        for (let i = first; i < last; i++) {
            const size = sizes[i - first];
            found[i] = Qt.rect(x, -size.height * less, size.width * less, size.height * less);
            x += (size.width + gap) * less;
        }
        return found;
    }

    Repeater {
        id: shots
        model: Switcher.windows
        Item {
            id: shot
            required property var modelData
            required property int index
            readonly property var place: preview.places[index] ?? null
            readonly property bool now: index === Switcher.selected
            // The chosen one; then the others of its app, and the next that Tab gives
            readonly property bool needed: now || (preview.chosen?.taken ?? false) && (index === (Switcher.selected + 1) % shots.count
                || Switcher.app !== null && index >= Switcher.app.first && index < Switcher.app.first + Switcher.app.count && Math.abs(index - Switcher.selected) < preview.most)
            readonly property rect at: place ?? Qt.rect(0, -preview.maxHeight, preview.maxWidth, preview.maxHeight)   // with none, only while it is captured

            readonly property alias full: picture.full
            readonly property alias taken: picture.taken
            readonly property alias taking: picture.taking

            readonly property bool up: place !== null && taken
            x: at.x
            y: -height
            width: Math.max(1, at.width)
            height: Math.max(1, at.height)
            visible: taking || up && opened.value > 0.005
            opacity: Math.max(taking ? preview.unseen : 0, up ? opened.words() : 0)
            // Out of the icon, and back into it
            transform: Scale {
                origin.x: preview.middle - shot.x
                origin.y: shot.height
                xScale: 0.8 + 0.2 * opened.still(1)
                yScale: 0.8 + 0.2 * opened.still(1)
            }

            AppGlass {
                anchors.fill: parent
                radius: Theme.menuRadius
                screen: preview.screen
                place: Qt.point(preview.origin.x + shot.x, preview.origin.y + shot.y)
                free: true
                lent: preview.behind
                lentPart: preview.behindPart
                lentPaper: preview.paper
                stain: BarTone.switcherStain
            }
            ClippingRectangle {
                id: box
                // Always as large as when it is the chosen one, and scaled: it is a picture, made again at each size it takes
                readonly property real fit: Math.min(1, preview.maxWidth / shot.full.width, (Math.min(preview.maxHeight, preview.room) - 2 * preview.frame) / shot.full.height)
                readonly property real shrunk: Math.max(0.01, (shot.width - 2 * preview.frame) / width)
                x: preview.frame
                y: preview.frame
                width: Math.max(1, Math.round(shot.full.width * fit))
                height: Math.max(1, Math.round(shot.full.height * fit))
                transformOrigin: Item.TopLeft
                transform: Scale { xScale: box.shrunk; yScale: Math.max(0.01, (shot.height - 2 * preview.frame) / box.height) }
                radius: (Theme.menuRadius - preview.frame) / Math.max(0.3, shrunk)
                color: "transparent"
                WindowPicture {
                    id: picture
                    anchors.fill: parent
                    address: shot.modelData.address.replace(/^0x/, "")
                    size: Qt.size(shot.modelData.size[0], shot.modelData.size[1])
                    on: preview.on
                    needed: shot.needed
                    settle: shot.now ? preview.settle : 1
                }
            }
            MouseArea { anchors.fill: parent; enabled: preview.on; onClicked: { Switcher.selected = shot.index; preview.picked(); } }
        }
    }
}
