import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import "trayOpen.js" as TrayOpen

// The menu of a tray icon. Scrolls when it would not fit. On top, a line that opens the app, when its own menu has none.
Item {
    id: menu

    property var handle: null   // the menu, as the app describes it
    property string name: ""    // of the app
    property bool opens: true   // it can be opened by its icon
    signal opened()
    signal chosen()
    readonly property bool lacks: opens && entries.all.length > 0 && !entries.all.some(entry => !entry.isSeparator && TrayOpen.opens(entry.text, name))

    // The sections of the app, between its separators, are plates as those of the other menus. They scroll with their lines. With more
    // than the glass can be cut into (hang.frag) it stays whole.
    property real apart: 1
    readonly property int most: 6
    readonly property var plates: {
        const list = [];
        for (const p of sections.plates) {
            const top = Math.max(0, p.y - view.contentY), bottom = Math.min(view.height, p.y + p.height - view.contentY);
            if (bottom > top) list.push(Qt.rect(p.x, top, p.width, bottom - top));
        }
        return list;
    }
    Sections {
        id: sections
        apart: entries.parts + (menu.lacks ? 1 : 0) <= menu.most ? menu.apart : 0
        width: menu.width
        ends: menu.lacks ? [Theme.menuRowHeight].concat(entries.ends.map(end => Theme.menuRowHeight + gap + end)) : entries.ends
    }

    implicitWidth: Theme.trayMenuWidth
    implicitHeight: Math.min(Theme.menuMaxHeight, column.implicitHeight + 20)

    Flickable {
        id: view
        anchors.fill: parent
        contentHeight: column.implicitHeight + 20
        interactive: contentHeight > Theme.menuMaxHeight
        boundsBehavior: Flickable.StopAtBounds
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view }

        ColumnLayout {
            id: column
            x: 16; y: 10
            width: menu.width - 32
            spacing: 0
            MenuRow {
                visible: menu.lacks
                icon: entries.all.some(entry => entry.icon) ? Icons.openIn : ""   // in line with those of the app
                text: menu.name ? "Open " + menu.name : "Open"
                closes: true
                onChosen: { menu.opened(); menu.chosen(); }
            }
            TrayEntries {
                id: entries
                Layout.fillWidth: true
                Layout.topMargin: menu.lacks ? sections.gap : 0
                gap: sections.gap
                handle: menu.handle
                onChosen: menu.chosen()
            }
        }
    }
}
