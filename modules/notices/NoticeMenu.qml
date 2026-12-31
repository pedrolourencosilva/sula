import QtQuick
import QtQuick.Layouts
import qs.common
import qs.modules.menus
import qs.pieces
import qs.services
import qs.common.state

// Two sections: do not disturb, and the notifications kept.
Item {
    id: menu
    signal chosen()
    readonly property var popup: contextMenu   // read by MenuHost

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        ends: {
            const kept = Theme.menuRowHeight + gap + slot.shown;
            return [Theme.menuRowHeight, kept, kept + clearing.shown];
        }
    }

    implicitWidth: Theme.noticeWidth
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: Notices.watching = true
    Component.onDestruction: Notices.watching = false

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        MenuRow {
            icon: Icons.bellOff
            text: "Do not disturb"
            tapSound: false
            onChosen: {
                Cove.toggle(!Notices.quiet);
                Notices.setQuiet(!Notices.quiet);
            }
            Switch {
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                on: Notices.quiet
                onFlipped: parent.press()
            }
        }

        Unfold {   // the list, or that there is none, in the same place
            id: slot
            Layout.topMargin: sections.gap
            open: true
            contentHeight: list.empty ? Theme.menuRowHeight : view.height
            Spring { id: some; target: list.empty ? 0 : 1; onRunningChanged: if (!running && target === 0) Qt.callLater(list.forget) }

            Label {
                x: 8 + Theme.menuIndent
                height: Theme.menuRowHeight
                opacity: Math.max(0, 1 - 2 * some.value)
                visible: opacity > 0
                text: "No notifications"
                color: Theme.dimmed
            }
            Flickable {
                id: view
                width: parent.width
                height: Math.min(list.implicitHeight, Theme.noticeListHeight)
                opacity: Math.max(0, Math.min(1, some.value))
                enabled: !list.empty
                contentHeight: list.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: interactive
                layer.enabled: edges.active
                layer.effect: edges.effect
                ScrollEdges { id: edges; viewport: view }
                NoticeList {
                    id: list
                    x: 8
                    width: parent.width - 16
                    onChosen: menu.chosen()
                    asked: contextMenu.open ? contextMenu.notice : null
                    onRightClicked: (notice, x, y, clear) => {
                        const p = list.mapToItem(menu, x, y);
                        contextMenu.offer(notice, p.x, p.y, clear);
                    }
                }
            }
        }
        Unfold {
            id: clearing
            open: !list.empty
            contentHeight: sections.gap + Theme.menuRowHeight
            opacity: Math.max(0, Math.min(1, some.value))
            transform: Translate { y: slot.offset }
            MenuRow {
                x: 8
                y: sections.gap
                width: parent.width - 16
                clickable: !list.empty
                icon: Icons.clear
                text: "Clear all"
                onChosen: Notices.clear()
            }
        }
    }

    NoticeCommands { id: contextMenu; area: menu }
    ContextCatcher { menu: contextMenu }
}
