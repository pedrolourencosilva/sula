pragma Singleton
import QtQuick
import Quickshell
import qs.common.options

// What the calendar's menu and widgets share about days: the first of the week, sums, and how an event's time reads.
Singleton {
    // The names of days and months, in the language of the rest of sula. The first day of the week follows the region
    readonly property var names: Qt.locale("en_GB")
    readonly property int first: Options.calendarFirstWeekday ?? (Qt.locale().firstDayOfWeek % 7)

    function startOf(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
    function add(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); }
    function same(a, b) { return startOf(a).getTime() === startOf(b).getTime(); }
    function weekOf(d) { return add(d, -((d.getDay() - first + 7) % 7)); }   // its first day
    function short(weekday) { return names.dayName(weekday, Locale.ShortFormat).slice(0, 3); }
    function monthTitle(d) { return names.standaloneMonthName(d.getMonth()) + " " + d.getFullYear(); }

    // Weekly classes would put a dot on every day, so only what does not repeat gets one.
    function marked(events, day) {
        return events.some(e => !e.repeats && e.start < add(day, 1) && (e.end > day || e.start >= day));
    }
    function upcoming(now) { return Agenda.between(now, add(now, 60)).filter(e => e.start > now); }
    function when(event, now) {   // the day only when it is another, and its month too
        return (same(event.start, now) ? "" : short(event.start.getDay())
                + (event.start - now > 6 * 86400000 ? " " + event.start.getDate()
                    + (event.start.getMonth() !== now.getMonth() ? " " + names.monthName(event.start.getMonth(), Locale.ShortFormat).slice(0, 3) : "") : "") + "  ")
            + (event.allDay ? "" : Qt.formatTime(event.start, "HH:mm"));
    }
}
