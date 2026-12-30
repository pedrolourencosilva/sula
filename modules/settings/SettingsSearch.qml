import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state
import "../../common/state/search.js" as Find

// The search of the settings: a field beside the title and results beside the navigation. Same matching as the launcher's. The arrows and Enter work too.
Item {
    id: search
    property var entries: []      // { id, name, page, icon, keywords }: what can be found
    property bool active: false   // the main menu is in sight
    property real listX: 0
    property real listY: 0
    property real margin: 0
    property alias field: box     // to place it
    signal chosen(var entry)
    property var whole: v => v   // to whole pixels of the display
    property var keys: null   // what the keys do while nothing is searched for: true when it took one
    readonly property alias typing: input

    readonly property var prepared: entries.map(Find.prepare)
    readonly property string query: input.text.trim()
    readonly property var results: query === "" ? [] : Find.find(prepared, query, {}, Date.now())
    // Keep the rows and their scroll position until the closing spring has hidden them.
    property var visibleResults: []
    property int selected: 0
    onResultsChanged: {
        if (query === "") return;
        visibleResults = results;
        selected = 0;
        scroll.stop();
        list.contentY = 0;
    }
    onQueryChanged: if (query === "" && shown === 0) visibleResults = []
    readonly property bool searching: query !== ""
    readonly property real shown: Math.max(0, Math.min(1, reveal.value))   // the results, over the blocks
    QuickSpring {   // the pace of a page
        id: reveal; quick: true
        target: search.searching ? 1 : 0
        onValueChanged: if (value <= 0 && search.query === "") search.visibleResults = []
    }

    // The field has the keyboard from the start, so that one just writes, but shows no cursor until
    // there is something written or it is clicked: nothing blinks while nobody is writing.
    property bool clicked: false
    readonly property bool writing: clicked || input.text !== ""
    function listen() { if (active) input.forceActiveFocus(); else input.focus = false; }
    onActiveChanged: listen()
    Component.onCompleted: Qt.callLater(listen)   // after ClickGuard
    function clear() { input.text = ""; clicked = false; }
    function choose(entry) {
        if (!entry) return;
        Cove.tap();
        clear();
        chosen(entry);
    }

    Rectangle {
        id: box
        width: Theme.settingsSearch
        height: Theme.settingsAction
        radius: Theme.tileRadius
        color: Theme.hairline
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.hairline
            opacity: glow.value
            QuickSpring { id: glow; quick: true; target: over.hovered ? 1 : 0 }
        }
        HoverHandler { id: over; cursorShape: Qt.IBeamCursor }
        MouseArea { anchors.fill: parent; onPressed: { search.clicked = true; input.forceActiveFocus(); } }
        Icon {
            id: lens
            x: 11
            anchors.verticalCenter: parent.verticalCenter
            size: Theme.smallIconSize
            path: Icons.search
            color: search.searching ? Theme.text : Theme.dimmed
        }
        TextInput {
            id: input
            anchors { left: lens.right; right: parent.right; leftMargin: 8; rightMargin: 12; verticalCenter: parent.verticalCenter }
            clip: text !== ""
            color: Theme.text
            selectionColor: Theme.settingsSelection(Theme.highlight)
            selectedTextColor: Theme.text
            renderType: TextInput.CurveRendering
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.weight: Theme.normalWeight
            font.variableAxes: TextLine.usual
            cursorDelegate: TextCursor {
                field: input
                visible: search.writing
                beating: field.activeFocus && search.writing
            }
            TapHandler { onPressedChanged: if (pressed) search.clicked = true }
            property int length0: 0
            onTextEdited: {
                Cove.typed(text.length < length0);
                length0 = text.length;
            }
            Keys.onPressed: e => {
                if (!search.searching && search.keys?.(e)) { e.accepted = true; return; }
                const count = search.results.length;
                e.accepted = true;
                if (e.key === Qt.Key_Down && count > 0) search.selected = (search.selected + 1) % count;
                else if (e.key === Qt.Key_Up && count > 0) search.selected = (search.selected + count - 1) % count;
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) search.choose(search.results[search.selected]);
                else e.accepted = false;
            }
            Label {
                visible: input.text === ""   // where what is written will be
                anchors.verticalCenter: parent.verticalCenter
                text: "Search"
                color: Theme.dimmed
            }
        }
    }

    Flickable {
        id: list
        x: search.listX
        y: search.listY
        width: search.whole(parent.width - x - search.margin)
        height: search.whole(parent.height - y)
        opacity: search.shown
        visible: opacity > 0
        enabled: search.searching
        clip: true
        layer.enabled: edges.active
        layer.textureSize: edges.texture
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: list; zoom: Settings.zoom; onTaken: scroll.stop() }
        contentHeight: search.visibleResults.length * Theme.launcherRow
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds

        onMovementStarted: scroll.stop()
        QuickSpring { id: scroll; moves: true; quick: true; onValueChanged: if (running || value === target) list.contentY = value }
        Connections {
            target: search
            function onSelectedChanged() {
                const top = search.selected * Theme.launcherRow - edges.depth;
                const end = top + Theme.launcherRow + 2 * edges.depth;
                const now = scroll.running ? scroll.target : list.contentY;
                const to = top < now ? Math.max(0, top)
                    : end > now + list.height ? Math.max(0, Math.min(list.contentHeight, end) - list.height) : now;
                if (to === now) return;
                if (!scroll.running) { scroll.value = list.contentY; scroll.velocity = 0; }
                scroll.target = to;
            }
        }

        Label {
            visible: search.visibleResults.length === 0
            height: Theme.launcherRow
            text: "No results"
            color: Theme.dimmed
        }
        SelectionBox {
            visible: search.visibleResults.length > 0
            y: place.value
            width: list.width
            height: Theme.launcherRow
            radius: Theme.settingsRadius
            tinted: true
            QuickSpring { id: place; moves: true; atOnce: true; target: search.selected * Theme.launcherRow }
        }
        Repeater {
            model: search.visibleResults
            Item {
                id: row
                required property var modelData
                required property int index
                y: index * Theme.launcherRow
                QuickSpring { id: chosen; atOnce: true; target: search.selected === row.index ? 1 : 0 }   // the box is on it
                width: list.width
                height: Theme.launcherRow
                Item {
                    anchors.fill: parent
                    scale: push.factor
                    opacity: push.shade
                    Icon { id: mark; x: Theme.settingsInset; anchors.verticalCenter: parent.verticalCenter; path: row.modelData.icon }
                    Label {
                        anchors { left: mark.right; leftMargin: Theme.settingsTileGap; right: location.left; rightMargin: Theme.settingsTileGap; verticalCenter: parent.verticalCenter }
                        elide: Text.ElideRight
                        text: row.modelData.name
                        font.weight: Theme.strongWeight
                    }
                    Label {
                        id: location
                        anchors { right: parent.right; rightMargin: Theme.settingsInset; verticalCenter: parent.verticalCenter }
                        width: Math.min(implicitWidth, parent.width / 2)
                        elide: Text.ElideRight
                        text: row.modelData.genericName
                        color: BarTone.lit(chosen.value)
                    }
                }
                PressSpring { id: push; held: mouse.pressed; contentSize: row.width }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: search.selected = row.index
                    onClicked: search.choose(row.modelData)
                }
            }
        }
    }
}
