import QtQuick
import qs.common
import qs.modules.menus
import qs.modules.notices
import qs.common.state
import qs.services

// Notifications in the bar.
BarItem {
    id: item
    required property MenuHost menus
    Component { id: noticeMenu; NoticeMenu { onChosen: menus.close() } }
    icon: Notices.quiet ? Icons.bellOff : Icons.bell
    iconTrim: Notices.quiet ? 1 : 2.5
    color: Notices.all.length > 0 ? ink : dimmedInk
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, noticeMenu)
    onLeftClicked: item.menus.toggle(item, noticeMenu)
    onMiddleClicked: {
        Cove.toggle(!Notices.quiet);
        Notices.setQuiet(!Notices.quiet);
    }
    Connections {
        target: Menus
        function onAsked(name) { item.menus.answer(name, "notices", item, noticeMenu); }
    }
}
