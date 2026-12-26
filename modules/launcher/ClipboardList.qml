import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// The clipboard history, in the launcher's glass. Only the rows in sight exist: a few, which
// take turns as it scrolls.
Item {
    id: list
    readonly property real fullHeight: Clipboard.results.length * Theme.launcherRow + (unfoldedFold?.wanted ?? 0)
    readonly property real viewHeight: Math.min((Theme.launcherRows + 0.7) * Theme.launcherRow, fullHeight)   // most of one more row, as in the launcher
    readonly property bool canClear: Clipboard.query === "" && Clipboard.entries.some(e => !e.pinned)
    readonly property real wanted: viewHeight + (canClear ? Theme.sectionGap + Theme.launcherRow : 0)   // the height it needs
    height: wanted
    signal menuWanted(var entry, real x, real y)   // a right click

    Component.onDestruction: Clipboard.forget()

    // The two rows that may be unfolded at once: one opening, the other closing.
    component Fold: Spring {
        moves: true
        property int row: -1
        property bool open: false
        property real wanted: 0
        target: open ? wanted : 0
    }
    Fold { id: foldA }
    Fold { id: foldB }
    readonly property var unfoldedFold: foldA.open ? foldA : foldB.open ? foldB : null
    function foldOf(index) { return foldA.row === index ? foldA : foldB.row === index ? foldB : null; }
    Connections {
        target: Clipboard
        function onUnfoldedChanged() {
            foldA.open = foldB.open = false;
            const row = Clipboard.unfolded;
            if (row < 0) return;
            const fold = list.foldOf(row) ?? (foldA.value < foldB.value ? foldA : foldB);
            if (fold.row !== row) { fold.wanted = 0; fold.snap(); fold.row = row; }
            fold.open = true;
        }
        function onResultsChanged() {   // other rows, so nothing to fold
            for (const fold of [foldA, foldB]) { fold.row = -1; fold.open = false; fold.snap(); }
            gap.snap();
            list.reveal();
        }
        function onSelectedChanged() { list.reveal(); }
        function onQueryChanged() {
            mouse.following = false;
            scroll.target = 0;
            scroll.snap();
            view.contentY = 0;
        }
        function onRemoved(index) {
            gap.row = index;
            gap.value = Theme.launcherRow;
            gap.start();
        }
    }
    Spring { id: gap; moves: true; property int row: 0 }   // where one was deleted, the rows below move up

    function rowTop(index) {
        return index * Theme.launcherRow + (foldA.row >= 0 && foldA.row < index ? foldA.value : 0)
            + (foldB.row >= 0 && foldB.row < index ? foldB.value : 0) + (index >= gap.row ? gap.value : 0);
    }
    function rowAt(y) {
        const end = Math.min(Clipboard.results.length, rows.first + rows.count);
        for (let i = rows.first; i < end; i++)
            if (y >= rowTop(i) && y < rowTop(i) + Theme.launcherRow + (foldOf(i)?.value ?? 0)) return i;
        return -1;
    }

    // Brings what the keyboard selected into view. Not for the mouse: the rows would run from it.
    property bool byMouse: false
    function reveal() {
        if (byMouse) return;
        mouse.following = false;
        const top = Clipboard.selected * Theme.launcherRow;
        const start = top - edges.depth;
        const end = top + Theme.launcherRow + (unfoldedFold?.wanted ?? 0) + edges.depth;
        const now = scroll.running ? scroll.target : view.contentY;
        const to = Math.max(0, Math.min(fullHeight - viewHeight, start < now ? start : end > now + viewHeight ? end - viewHeight : now));
        if (to === view.contentY && !scroll.running) return;
        if (!scroll.running) { scroll.value = view.contentY; scroll.velocity = 0; }
        scroll.quick = Clipboard.keyed;
        scroll.target = to;
        scroll.start();
    }
    // The menu of the one selected, against its "more"
    function offer() {
        menuWanted(Clipboard.current, width - 4 - (Clipboard.canUnfold(Clipboard.current) ? 24 : 0) - 12, rowTop(Clipboard.selected) - view.contentY + Theme.launcherRow - 6);
    }
    Connections { target: Clipboard; function onOffered() { list.offer(); } }
    Connections { target: list.unfoldedFold; function onWantedChanged() { list.reveal(); } }
    QuickSpring {
        id: scroll; moves: true
        onValueChanged: if (running || value === target) view.contentY = value
    }

    Spring { id: edge; moves: true; target: list.viewHeight }   // moves with the glass

    Flickable {
        id: view
        width: parent.width
        height: Math.max(0, edge.value)
        contentHeight: Math.max(list.fullHeight, 0)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view; over: mouse; out: 8; onTaken: scroll.stop() }
        onMovementStarted: scroll.stop()
        onContentYChanged: if (mouse.following && !scroll.running) Qt.callLater(mouse.followScroll)

        Rectangle {   // what is selected
            visible: Clipboard.current !== null && Clipboard.current.kind !== "none"
            y: view.contentY + place.value
            width: view.width
            height: Theme.launcherRow
            radius: Theme.tileRadius
            color: Theme.highlight
            QuickSpring {
                id: place; moves: true; quick: true
                target: list.rowTop(Clipboard.selected) - (scroll.quick && scroll.running ? scroll.target : view.contentY)   // it stays still, and the rows go under it
            }
        }
        Repeater {
            id: rows
            readonly property int first: Math.max(0, Math.floor((view.contentY - foldA.value - foldB.value - gap.value) / Theme.launcherRow))
            // Enough to fill the view even when a long entry above is unfolded.
            model: Theme.launcherRows + 2 + Math.ceil(2 * Theme.clipboardUnfolded / Theme.launcherRow)
            Entry {}
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: view
        enabled: Clipboard.open
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point last: Qt.point(-1, -1)
        property bool following: false
        readonly property int over: containsMouse ? list.rowAt(mouseY + view.contentY) : -1   // the row under the pointer
        readonly property bool unfolds: Clipboard.canUnfold(Clipboard.results[over] ?? null)
        readonly property bool onArrow: unfolds && mouseX > width - Theme.launcherRow + 8
        readonly property bool onDots: !onArrow && mouseX > width - Theme.launcherRow - (unfolds ? 16 : -8)
        function pick(y) {
            const row = list.rowAt(y + view.contentY);
            if (row < 0) return false;
            list.byMouse = true;
            following = true;
            Clipboard.select(row);
            list.byMouse = false;
            return true;
        }
        function followScroll() {
            if (enabled && following && !scroll.running && Clipboard.unfolded < 0 && last.x >= 0 && last.y >= 0 && last.y < height)
                pick(last.y);
        }
        onWheel: wheel => {
            last = Qt.point(wheel.x, wheel.y);
            following = true;
            scroll.stop();
            followScroll();
            wheel.accepted = false;
        }
        // Ignore synthetic moves when the panel opens under a stationary pointer.
        onPositionChanged: e => {
            const now = Qt.point(e.x, e.y);
            // Not out of an unfolded entry, which would fold under the pointer.
            if (last.x >= 0 && (now.x !== last.x || now.y !== last.y) && Clipboard.unfolded < 0) pick(e.y);
            last = now;
        }
        onExited: last = Qt.point(-1, -1)
        function y0(y) { return y + view.contentY - list.rowTop(Clipboard.selected); }   // in the row
        onClicked: e => {
            if (!pick(e.y) || Clipboard.current.kind === "none") return;
            // All the way down the unfolded entry: a second click may land lower, if it scrolled.
            if (e.button === Qt.LeftButton && onDots && y0(e.y) < Theme.launcherRow) list.offer();
            else if (e.button === Qt.LeftButton && onArrow && Clipboard.canUnfold(Clipboard.current)) {
                Cove.tap();
                if (Clipboard.unfolded === Clipboard.selected) Clipboard.fold();
                else Clipboard.unfold();
            } else if (e.button === Qt.LeftButton) Clipboard.choose((e.modifiers & Qt.ShiftModifier) !== 0);
            else list.menuWanted(Clipboard.current, e.x, e.y);
        }
    }

    Item {   // deletes all but what is pinned, at a second click, as the power actions (ControlMenu)
        id: clearAll
        readonly property bool pins: Clipboard.entries.some(e => e.pinned)
        property bool sure: false
        property real askedAt: 0
        onSureChanged: if (sure) { askedAt = Date.now(); doubt.restart(); }
        Timer { id: doubt; interval: 4000; onTriggered: clearAll.sure = false }
        Connections { target: list; function onCanClearChanged() { clearAll.sure = false; } }
        y: edge.value + Theme.sectionGap
        width: parent.width
        height: Theme.launcherRow
        opacity: Math.max(0, Math.min(1, shown.value))
        visible: opacity > 0
        Spring { id: shown; target: list.canClear ? 1 : 0 }

        Rectangle {
            anchors.fill: parent
            radius: Theme.tileRadius
            color: Theme.highlight
            opacity: Math.max(0, Math.min(1, light.value))
            QuickSpring { id: light; quick: true; target: clearMouse.containsMouse ? 1 : 0 }
        }
        Item {
            x: 8
            width: Theme.launcherIcon
            height: parent.height
            Icon { anchors.centerIn: parent; path: Icons.clear; color: Theme.dimmed }
        }
        Label {
            x: Theme.launcherIndent - 8
            height: parent.height
            text: "Clear all"
            opacity: 1 - ask.opacity
        }
        Label {
            id: ask
            x: Theme.launcherIndent - 8
            height: parent.height
            text: clearAll.pins ? "Clear all but pinned" : "Clear all now"
            opacity: Math.max(0, Math.min(1, asked.value))
            Spring { id: asked; target: clearAll.sure ? 1 : 0 }
        }
        MouseArea {
            id: clearMouse
            anchors.fill: parent
            enabled: Clipboard.open && list.canClear
            hoverEnabled: true
            onContainsMouseChanged: if (!containsMouse) clearAll.sure = false
            onClicked: {
                if (!clearAll.sure) clearAll.sure = true;
                else if (Date.now() - clearAll.askedAt > 400) { clearAll.sure = false; Clipboard.clear(); }   // a double click is not an answer
                else return;
                Cove.tap();
            }
        }
    }

    component Entry: Item {
        id: row
        required property int index
        // Which entry it shows: the first in sight that is a multiple away.
        readonly property int at: rows.first + ((index - rows.first) % rows.count + rows.count) % rows.count
        readonly property var entry: Clipboard.results[at] ?? null
        readonly property string key: entry?.key ?? ""
        readonly property var fold: list.foldOf(at)
        readonly property bool near: entry !== null && y < view.contentY + view.height && y + height > view.contentY
        visible: entry !== null
        y: list.rowTop(at)
        width: view.width
        height: Theme.launcherRow + Math.max(0, fold?.value ?? 0)
        clip: all.active   // from before it opens: what it holds is drawn first

        // The image, taken out of the history only for the rows in sight.
        property string picture: ""
        readonly property bool wantsPicture: entry?.kind === "image" && near
        onKeyChanged: { picture = ""; extract.restart(); Qt.callLater(slide.snap); }   // another entry took this row: no gliding
        onWantsPictureChanged: extract.restart()
        Timer {   // not while it scrolls past
            id: extract
            interval: 40
            onTriggered: {
                if (!row.wantsPicture || row.picture !== "") return;
                decoder.running = false;
                decoder.key = row.key;
                decoder.command = ["sh", "-c", `
                    umask 077; mkdir -p "$1" && cd "$1" || exit
                    [ -e "$2" ] || { cliphist -db-path "$3" decode "$4" > "$2.part" && mv "$2.part" "$2"; }
                `, "sh", Clipboard.pictures, row.key, Clipboard.path(row.entry.places[0]), row.entry.places[0].id];
                decoder.running = true;
            }
        }
        Process {
            id: decoder
            property string key: ""
            onExited: code => { if (code === 0 && key === row.key) row.picture = "file://" + Clipboard.pictures + "/" + key; }
        }

        Item {
            x: 8
            y: (Theme.launcherRow - height) / 2
            width: Theme.launcherIcon
            height: Theme.launcherIcon
            Icon {
                anchors.centerIn: parent
                visible: row.entry?.glyph !== undefined && row.entry.kind !== "color"
                path: row.entry?.pinned ? Icons.pin : row.entry?.glyph ?? ""
                color: BarTone.lit(chosen.value)
            }
            Rectangle {
                anchors.centerIn: parent
                visible: row.entry?.kind === "color"
                width: Theme.iconSize
                height: width
                radius: 5
                color: row.entry?.color ?? "transparent"
                border { width: 1; color: Theme.outline }
            }
            ClippingRectangle {
                anchors.fill: parent
                visible: row.entry?.kind === "image"
                radius: 5
                color: Theme.hairline
                Image {
                    anchors.fill: parent
                    source: row.picture
                    sourceSize: Qt.size(48, 48)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }
        }
        QuickSpring { id: chosen; quick: true; target: Clipboard.selected === row.at ? 1 : 0 }   // the box is on it
        // How far the text on the right stays from the edge: the arrow and the pin push it left, and it glides there.
        QuickSpring {
            id: slide; moves: true; quick: true
            target: 8 + (arrow.visible ? 24 : 0) + (dots.visible ? 24 : 0) + (pinned.visible ? 24 : 0)
        }
        Label {
            id: title
            x: Theme.launcherIndent - 8
            width: row.width - x - slide.value - (detail.visible ? detail.implicitWidth + 12 : 0)
            height: Theme.launcherRow
            text: row.entry?.title ?? ""
            color: row.entry?.kind === "none" ? Theme.dimmed : Theme.text
            elide: Text.ElideRight
        }
        Label {
            id: detail
            visible: text !== ""
            anchors { right: parent.right; rightMargin: slide.value }
            height: Theme.launcherRow
            text: row.entry?.detail ?? ""
            color: BarTone.lit(chosen.value)
        }
        Icon {   // an image or a colour keeps its own on the left
            id: pinned
            visible: row.entry?.pinned === true && row.entry.kind !== "text"
            anchors { right: parent.right; rightMargin: 8 + (arrow.visible ? 24 : 0) + (dots.visible ? 24 : 0) }
            y: (Theme.launcherRow - height) / 2
            path: Icons.pin
            color: BarTone.lit(chosen.value)
        }
        Item {   // it has a menu: the same as with the right button
            id: dots
            visible: row.entry !== null && row.entry.kind !== "none" && (Clipboard.selected === row.at || mouse.over === row.at)
            anchors { right: parent.right; rightMargin: 4 + (arrow.visible ? 24 : 0) }
            width: 24
            height: Theme.launcherRow
            Rectangle {
                anchors.centerIn: parent
                width: 24
                height: 24
                radius: 7
                color: Theme.highlight
                opacity: Math.max(0, Math.min(1, near.value))
                Spring { id: near; target: mouse.over === row.at && mouse.onDots ? 1 : 0 }
            }
            Icon {
                anchors.centerIn: parent
                size: Theme.smallIconSize
                path: Icons.more
                color: BarTone.lit(near.value)
                scale: tap.factor
                PressSpring { id: tap; held: mouse.pressed && mouse.onDots && mouse.over === row.at; contentSize: Theme.smallIconSize; symbol: Icons.more }
            }
        }
        Item {   // it unfolds
            id: arrow
            visible: (Clipboard.selected === row.at || mouse.over === row.at) && Clipboard.canUnfold(row.entry)
            readonly property bool hovered: mouse.over === row.at && mouse.onArrow
            anchors { right: parent.right; rightMargin: 4 }
            width: 24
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
                Spring { id: turn; moves: true; target: Clipboard.unfolded === row.at ? 90 : 0 }
            }
        }

        Loader {   // all of it
            id: all
            active: row.fold !== null && (row.fold.open || row.fold.value > 0.5)
            x: title.x
            y: Theme.launcherRow + Theme.clipboardGap
            sourceComponent: row.entry?.kind === "image" ? wholeImage : wholeText
        }
        Component {
            id: wholeImage
            ClippingRectangle {
                id: frame
                readonly property real room: row.width - title.x - 8
                readonly property real imageWidth: row.entry?.width || image.implicitWidth
                readonly property real imageHeight: row.entry?.height || image.implicitHeight
                readonly property real fit: Math.min(1, room / (imageWidth || 1), (Theme.clipboardUnfolded - 8) / (imageHeight || 1))
                width: imageWidth * fit
                height: imageHeight * fit
                radius: 8
                color: "transparent"
                onHeightChanged: measure()
                Component.onCompleted: measure()
                function measure() { if (height > 0 && row.fold) row.fold.wanted = height + 8 + Theme.clipboardGap; }
                Image {
                    id: image
                    anchors.fill: parent
                    source: row.picture
                    sourceSize: Qt.size(frame.room * 2, Theme.clipboardUnfolded * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
            }
        }
        Component {
            id: wholeText
            Flickable {
                id: reader
                width: row.width - title.x - 8
                height: Math.min(contentHeight, Theme.clipboardUnfolded - 8)
                contentHeight: whole.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                clip: true
                layer.enabled: ends.active
                layer.effect: ends.effect
                ScrollEdges { id: ends; viewport: reader }
                LongText {
                    id: whole
                    width: parent.width
                    viewport: reader
                    color: Theme.dimmed
                }
                AfterDrawn { id: drawn }
                Process {   // the list only has the start of it
                    running: true
                    command: ["sh", "-c", `cliphist -db-path "$1" decode "$2" | head -c 10000`, "sh",
                        row.entry ? Clipboard.path(row.entry.places[0]) : "", row.entry?.places[0].id ?? ""]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            whole.text = text.replace(/�+$/, "").replace(/\t/g, "    ").replace(/\s+$/, "");
                            whole.forceLayout();   // its height, now
                            drawn.then(() => { if (row.fold) row.fold.wanted = Math.min(whole.implicitHeight, Theme.clipboardUnfolded - 8) + 8 + Theme.clipboardGap; });
                        }
                    }
                }
            }
        }
    }
}
