import QtQuick
import Quickshell
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.common.state

// Date and time, in the system's language.
BarItem {
    id: item
    required property MenuHost menus
    readonly property SystemClock clock: SystemClock { precision: SystemClock.Minutes }
    readonly property date now: clock.date
    readonly property string day: Qt.locale().dayName(now.getDay(), Locale.ShortFormat).slice(0, 3)
    readonly property string month: Qt.locale().monthName(now.getMonth(), Locale.ShortFormat).slice(0, 3)

    fontWeight: Theme.strongWeight
    readonly property string date: ModuleOptions.showDate ? day + " " + Qt.formatDate(now, "dd") + " " + month : ""
    readonly property string time: Qt.formatTime(now, ModuleOptions.twelveHour ? "h:mm AP" : "HH:mm")
    text: upright ? "" : (date !== "" ? date + "   " : "") + time
    tooltip: ModuleOptions.showDate ? "" : now.toLocaleDateString(Qt.locale(), Locale.LongFormat)
    lead: upright ? standing : null
    Component {   // on an upright bar: the date turned, and the hours over the minutes
        id: standing
        Column {
            Standing { visible: self.date !== ""; text: self.date; color: self.color; fontWeight: self.fontWeight }
            Item { visible: self.date !== ""; width: 1; height: 5 }
            Repeater {
                model: self.time.split(/[: ]/)
                Label {
                    required property string modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    lineHeight: 0.9
                    text: modelData
                    color: self.color
                    font.weight: self.fontWeight
                }
            }
        }
    }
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
