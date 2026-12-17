import QtQuick
import qs.common

// Notifications in the bar.
BarItem {
    id: item
    required property MenuHost menus
    Component { id: noticeMenu; NoticeMenu { onChosen: menus.close() } }
    icon: Notices.quiet ? Icons.bellOff : Icons.bell
    color: Notices.all.length > 0 ? Theme.text : Theme.dimmed
    active: item.menus.openItem === item
    onLeftClicked: item.menus.toggle(item, noticeMenu)
}
