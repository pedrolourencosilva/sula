import QtQuick
import QtQuick.Layouts
import qs.common

// Two sections: do not disturb, and the notifications kept.
Item {
    id: menu
    signal chosen()
    readonly property var popup: contextMenu   // read by MenuHost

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
            }
        }

        Label {
            visible: Notices.all.length === 0
            Layout.topMargin: Theme.sectionGap - 2
            Layout.preferredHeight: Theme.menuRowHeight
            Layout.leftMargin: Theme.menuIndent
            text: "No notifications"
            color: Theme.dimmed
        }
        Flickable {
            id: view
            visible: Notices.all.length > 0
            Layout.topMargin: Theme.sectionGap - 2
            Layout.leftMargin: -8    // room for highlights
            Layout.rightMargin: -8
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(list.implicitHeight, Theme.noticeListHeight)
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
        MenuRow {
            visible: Notices.all.length > 0
            Layout.topMargin: Theme.sectionGap - 2
            transform: Translate { y: list.offset }
            icon: Icons.clear
            text: "Clear all"
            onChosen: Notices.clear()
        }
    }

    NoticeCommands { id: contextMenu; area: menu }
    MouseArea {   // while it is open, a press anywhere else closes it; the right button goes on, to what has a menu there
        anchors.fill: parent
        enabled: contextMenu.open
        hoverEnabled: enabled
        acceptedButtons: Qt.AllButtons
        onPressed: e => { contextMenu.open = false; e.accepted = e.button !== Qt.RightButton; }
        onWheel: contextMenu.open = false
    }
}
