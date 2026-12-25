import QtQuick
import QtQuick.Layouts
import qs.common
import "../common/trayOpen.js" as TrayOpen
import qs.pieces

// The menu of a tray icon. Scrolls when it would not fit. On top, a line that opens the app, when its own menu has none (Pedro, 2026-12-24).
Item {
    id: menu

    property var handle: null   // the menu, as the app describes it
    property string name: ""    // of the app
    property bool opens: true   // it can be opened by its icon
    signal opened()
    signal chosen()
    readonly property bool lacks: opens && entries.all.length > 0 && !entries.all.some(entry => !entry.isSeparator && TrayOpen.opens(entry.text, name))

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
                onChosen: { menu.opened(); menu.chosen(); }
            }
            TrayEntries {
                id: entries
                Layout.fillWidth: true
                Layout.topMargin: menu.lacks ? Theme.sectionGap - 2 : 0
                handle: menu.handle
                onChosen: menu.chosen()
            }
        }
    }
}
