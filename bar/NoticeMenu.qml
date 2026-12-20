import QtQuick
import Quickshell
import QtQuick.Layouts
import qs.common

// Two sections: do not disturb, and the notifications kept.
Item {
    id: menu
    signal chosen()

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
            NoticeList {
                id: list
                x: 8
                width: parent.width - 16
                onChosen: menu.chosen()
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

        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.tune
            text: "Notification settings"
            onChosen: Settings.showPage("notifications", "", menu.QsWindow.window?.screen?.name)
        }
    }
}
