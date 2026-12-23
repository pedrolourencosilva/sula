import QtQuick
import Quickshell
import qs.common

// Date and time, in the system's language.
BarItem {
    id: item
    required property MenuHost menus
    readonly property SystemClock clock: SystemClock { precision: SystemClock.Minutes }
    readonly property date now: clock.date
    readonly property string day: Qt.locale().dayName(now.getDay(), Locale.ShortFormat).slice(0, 3)
    readonly property string month: Qt.locale().monthName(now.getMonth(), Locale.ShortFormat).slice(0, 3)

    fontWeight: Theme.strongWeight
    text: (ModuleOptions.showDate ? day + " " + Qt.formatDate(now, "dd") + " " + month + "   " : "")
        + Qt.formatTime(now, ModuleOptions.twelveHour ? "h:mm AP" : "HH:mm")
    active: menus.openItem === item
    onLeftPressed: menus.prepare(item, calendar)
    onLeftClicked: menus.toggle(item, calendar)
    Component { id: calendar; CalendarMenu {} }
    Connections {
        target: Menus
        function onAsked(name) { item.menus.answer(name, "calendar", item, calendar); }
        function onSought(ask) { item.menus.offer(ask, "calendar", item, calendar); }
    }
}
