import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import qs.common

// The clipboard history, in the launcher's glass. Only the rows in sight exist: a few, which
// take turns as it scrolls.
Item {
    id: list
    readonly property real fullHeight: Clipboard.results.length * Theme.launcherRow + (unfoldedFold?.wanted ?? 0)
    readonly property real wanted: Math.min(Theme.launcherRows * Theme.launcherRow, fullHeight)   // the height it needs
    signal menuWanted(var entry, real x, real y)   // a right click

    Component.onDestruction: Clipboard.forget()

    // The two rows that may be unfolded at once: one opening, the other closing.
    component Fold: Spring {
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
        function onQueryChanged() { scroll.target = 0; scroll.snap(); view.contentY = 0; }
        function onRemoved(index) {
            gap.row = index;
            gap.value = Theme.launcherRow;
            gap.start();
        }
    }
    Spring { id: gap; property int row: 0 }   // where one was deleted, the rows below move up

    function rowTop(index) {
        return index * Theme.launcherRow + (foldA.row >= 0 && foldA.row < index ? foldA.value : 0)
            + (foldB.row >= 0 && foldB.row < index ? foldB.value : 0) + (index >= gap.row ? gap.value : 0);
    }
    function rowAt(y) {
        for (let i = 0; i < Clipboard.results.length; i++)
            if (y >= rowTop(i) && y < rowTop(i) + Theme.launcherRow + (foldOf(i)?.value ?? 0)) return i;
        return -1;
    }

    // Brings what the keyboard selected into view. Not for the mouse: the rows would run from it.
    property bool byMouse: false
    function reveal() {
        if (byMouse) return;
        const start = Clipboard.selected * Theme.launcherRow;
        const end = start + Theme.launcherRow + (unfoldedFold?.wanted ?? 0);
        const now = scroll.running ? scroll.target : view.contentY;
        const to = Math.max(0, Math.min(fullHeight - wanted, start < now ? start : end > now + wanted ? end - wanted : now));
        if (to === view.contentY && !scroll.running) return;
        if (!scroll.running) { scroll.value = view.contentY; scroll.velocity = 0; }
        scroll.target = to;
        scroll.start();
    }
    Connections { target: list.unfoldedFold; function onWantedChanged() { list.reveal(); } }
    Spring {
        id: scroll
        onValueChanged: if (running) view.contentY = value
    }

    Flickable {
        id: view
        anchors.fill: parent
        contentHeight: Math.max(list.fullHeight, 0)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onMovementStarted: scroll.stop()

        Rectangle {   // what is selected
            visible: Clipboard.current !== null && Clipboard.current.kind !== "none"
            y: place.value
            width: view.width
            height: Theme.launcherRow
            radius: Theme.tileRadius
            color: Theme.highlight
            Spring { id: place; target: Clipboard.selected * Theme.launcherRow }
        }
        Repeater {
            id: rows
            readonly property int first: Math.max(0, Math.floor(view.contentY / Theme.launcherRow) - Math.ceil((foldA.value + foldB.value) / Theme.launcherRow))
            // Enough to fill the view even when a long entry above is unfolded.
            model: Theme.launcherRows + 2 + Math.ceil(2 * Theme.clipboardUnfolded / Theme.launcherRow)
            Entry {}
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: Clipboard.open
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point last: Qt.point(-1, -1)
        function pick(e) {
            const row = list.rowAt(e.y + view.contentY);
            if (row < 0) return false;
            list.byMouse = true;
            Clipboard.select(row);
            list.byMouse = false;
            return true;
        }
        // Only when the pointer really moves, and not when the rows move under it.
        onPositionChanged: e => {
            const now = Qt.point(e.x, e.y);
            // Not out of an unfolded entry, which would fold under the pointer.
            if (last.x >= 0 && (now.x !== last.x || now.y !== last.y) && Clipboard.unfolded < 0) pick(e);
            last = now;
        }
        onExited: last = Qt.point(-1, -1)
        onClicked: e => {
            if (!pick(e) || Clipboard.current.kind === "none") return;
            if (e.button === Qt.LeftButton) Clipboard.choose((e.modifiers & Qt.ShiftModifier) !== 0);
            else list.menuWanted(Clipboard.current, e.x, e.y);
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
        clip: height > Theme.launcherRow + 0.5

        // The image, taken out of the history only for the rows in sight.
        property string picture: ""
        readonly property bool wantsPicture: entry?.kind === "image" && near
        onKeyChanged: { picture = ""; extract.restart(); }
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
                color: Theme.dimmed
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
        Label {
            id: title
            x: Theme.launcherIndent - 8
            width: row.width - x - 8 - (detail.visible ? detail.implicitWidth + 12 : 0) - (pinned.visible ? 24 : 0) - (arrow.visible ? 20 : 0)
            height: Theme.launcherRow
            text: row.entry?.title ?? ""
            color: row.entry?.kind === "none" ? Theme.dimmed : Theme.text
            elide: Text.ElideRight
        }
        Label {
            id: detail
            visible: text !== ""
            anchors { right: parent.right; rightMargin: 8 + (arrow.visible ? 20 : 0) + (pinned.visible ? 24 : 0) }
            height: Theme.launcherRow
            text: row.entry?.detail ?? ""
            color: Theme.dimmed
        }
        Icon {   // an image or a colour keeps its own on the left
            id: pinned
            visible: row.entry?.pinned === true && row.entry.kind !== "text"
            anchors { right: parent.right; rightMargin: 8 + (arrow.visible ? 20 : 0) }
            y: (Theme.launcherRow - height) / 2
            path: Icons.pin
            color: Theme.dimmed
        }
        Label {   // it unfolds
            id: arrow
            visible: Clipboard.selected === row.at && Clipboard.canUnfold(row.entry)
            anchors { right: parent.right; rightMargin: 10 }
            height: Theme.launcherRow
            text: "›"
            color: Theme.dimmed
            rotation: turn.value
            Spring { id: turn; target: Clipboard.unfolded === row.at ? 90 : 0 }
        }

        Loader {   // all of it
            active: row.fold !== null && (row.fold.open || row.fold.value > 0.5)
            x: title.x
            y: Theme.launcherRow
            sourceComponent: row.entry?.kind === "image" ? wholeImage : wholeText
        }
        Component {
            id: wholeImage
            ClippingRectangle {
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
                function measure() { if (height > 0 && row.fold) row.fold.wanted = height + 8; }
                Image {
                    id: image
                    anchors.fill: parent
                    source: row.picture
                    sourceSize: Qt.size(parent.room * 2, Theme.clipboardUnfolded * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
            }
        }
        Component {
            id: wholeText
            Flickable {
                width: row.width - title.x - 8
                height: Math.min(contentHeight, Theme.clipboardUnfolded - 8)
                contentHeight: whole.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                clip: true
                Label {
                    id: whole
                    width: parent.width
                    wrapMode: Text.Wrap
                    verticalAlignment: Text.AlignTop
                    color: Theme.dimmed
                }
                Process {   // the list only has the start of it
                    running: true
                    command: ["sh", "-c", `cliphist -db-path "$1" decode "$2" | head -c 10000`, "sh",
                        row.entry ? Clipboard.path(row.entry.places[0]) : "", row.entry?.places[0].id ?? ""]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            whole.text = text.replace(/�+$/, "").replace(/\t/g, "    ").replace(/\s+$/, "");
                            if (row.fold) row.fold.wanted = Math.min(whole.implicitHeight, Theme.clipboardUnfolded - 8) + 8;
                        }
                    }
                }
            }
        }
    }
}
