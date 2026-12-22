import QtQuick
import qs.common

// The menu of a tray icon. Scrolls when it would not fit.
Item {
    id: menu

    property var handle: null   // the menu, as the app describes it
    signal chosen()

    implicitWidth: Theme.trayMenuWidth
    implicitHeight: Math.min(Theme.menuMaxHeight, entries.implicitHeight + 20)

    Flickable {
        id: view
        anchors.fill: parent
        contentHeight: entries.implicitHeight + 20
        interactive: contentHeight > Theme.menuMaxHeight
        boundsBehavior: Flickable.StopAtBounds
        layer.enabled: edges.active
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view }

        TrayEntries {
            id: entries
            x: 16; y: 10
            width: menu.width - 32
            handle: menu.handle
            onChosen: menu.chosen()
        }
    }
}
