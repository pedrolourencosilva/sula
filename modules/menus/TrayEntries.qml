import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.pieces

// The entries of a tray menu, or of one of its submenus. A submenu unfolds under its
// entry; one at a time. The app's separators become gaps between sections.
ColumnLayout {
    id: entries

    property var handle: null
    property bool nested: false
    property var unfolded: null   // entry whose submenu is open
    signal chosen()

    readonly property var all: opener.children?.values ?? []

    // For the plates of TrayMenu: how far down each section goes, with the submenus still moving
    property int gap: Theme.sectionGap - 2
    readonly property int parts: 1 + all.filter((e, i) => e.isSeparator && i > 0 && i < all.length - 1 && !all[i + 1].isSeparator).length
    readonly property var ends: {
        const list = [];
        let down = 0;
        for (let i = 0; i < repeater.count; i++) {
            const one = repeater.itemAt(i);
            if (!one) continue;
            if (one.startsSection) { list.push(down); down += gap; }
            down += one.tall;
        }
        return list.concat([down]);
    }

    spacing: 0
    onHandleChanged: unfolded = null

    QsMenuOpener { id: opener; menu: entries.handle }

    Repeater {
        id: repeater
        model: ScriptModel { values: entries.all.filter(e => !e.isSeparator) }   // keeps the rows that stay

        ColumnLayout {
            id: entry
            required property var modelData
            required property int index
            readonly property bool startsSection: index > 0
                && (entries.all[entries.all.indexOf(modelData) - 1]?.isSeparator ?? false)

            // Submenus still moving above this entry carry it along.
            readonly property var previous: index > 0 ? repeater.itemAt(index - 1) : null
            readonly property real shift: previous ? previous.shift + previous.unfoldOffset : 0
            readonly property real unfoldOffset: submenu.offset
            readonly property real tall: Theme.menuRowHeight + submenu.shown
            transform: Translate { y: entry.shift }

            Layout.fillWidth: true
            Layout.topMargin: startsSection ? entries.gap : 0
            spacing: 0

            MenuRow {
                enabled: entry.modelData?.enabled ?? false
                text: entry.modelData?.text ?? ""
                iconSource: entry.modelData?.icon ?? ""
                color: !enabled ? Theme.disabled : entries.nested ? Theme.dimmed : Theme.text
                mark: entry.modelData?.checkState === Qt.Checked ? Icons.check : ""
                arrow: entry.modelData?.hasChildren ?? false
                turned: submenu.open
                closes: !arrow
                onChosen: {
                    if (arrow) {
                        entries.unfolded = submenu.open ? null : entry.modelData;
                    } else {
                        entry.modelData.triggered();
                        entries.chosen();
                    }
                }
            }
            Unfold {
                id: submenu
                readonly property real fullHeight: loader.item?.implicitHeight ?? 0
                open: entry.modelData !== null && entries.unfolded === entry.modelData
                // A long submenu scrolls. Deeper ones count as part of it.
                contentHeight: entries.nested ? fullHeight : Math.min(fullHeight, Theme.menuListHeight)

                Flickable {
                    id: view
                    width: parent.width
                    height: submenu.contentHeight
                    contentHeight: submenu.fullHeight
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    layer.enabled: edges.active
                    layer.effect: edges.effect
                    ScrollEdges { id: edges; viewport: view }

                    Loader {   // by file name: a type cannot contain itself
                        id: loader
                        x: 20   // 8 of room for highlights, 12 of indent
                        width: parent.width - 28
                        active: submenu.open || submenu.visible
                        source: "TrayEntries.qml"
                        onLoaded: {
                            item.nested = true;
                            item.handle = entry.modelData;
                        }
                    }
                    Connections {
                        target: loader.item
                        function onChosen() { entries.chosen(); }
                    }
                }
            }
        }
    }
}
