import QtQuick
import qs.common
import qs.modules.menus
import qs.services

// The calendar on the desktop: the "next" event, the "week" with what is coming, or the "month". Without a
// calendar added, the week and the month show only the days.
// What it shows is kept in plain values, which stay the same from minute to minute: it draws only when one changes.
Item {
    id: calendar
    required property string version
    required property date now
    required property bool covered

    readonly property date today: Days.startOf(now)
    readonly property date month: new Date(now.getFullYear(), now.getMonth(), 1)
    readonly property date firstDay: Days.weekOf(version === "month" ? month : today)
    readonly property int days: version === "month" ? 42 : 7

    // Covered, the events wait too
    property var marks: []          // whether each day has a dot
    property var coming: []         // { title, when, left }
    readonly property string found: covered ? "" : JSON.stringify({
        marks: version === "next" ? [] : marksOf(Agenda.between(firstDay, Days.add(firstDay, days))),
        coming: Days.upcoming(now).slice(0, version === "week" ? 2 : 1).map(e => ({ title: e.title, when: Days.when(e, now), left: leftTo(e) }))
    })
    onFoundChanged: read()
    function read() { if (found !== "") ({ marks, coming } = JSON.parse(found)); }
    function marksOf(events) { return Array.from({ length: days }, (_, i) => Days.marked(events, Days.add(firstDay, i))); }
    function leftTo(event) {   // only the next event says it: it changes at every minute
        if (version !== "next" || event.allDay || !Days.same(event.start, now)) return "";
        const minutes = Math.ceil((event.start - now) / 60000);
        return minutes < 60 ? "in " + minutes + " min" : "in " + Math.floor(minutes / 60) + " h" + (minutes % 60 ? " " + minutes % 60 : "");
    }

    // The calendars are read again twice an hour while in sight, or sooner after a failure (no network yet, at login).
    onNowChanged: if (!covered && now.getMinutes() % (Agenda.failed ? 5 : 30) === 0) Agenda.refresh()
    onCoveredChanged: if (!covered) Agenda.refresh()
    Component.onCompleted: { read(); if (!covered) Agenda.refresh(); }

    Loader {
        anchors { fill: parent; margins: Theme.widgetGap }
        sourceComponent: calendar.version === "next" ? next : calendar.version === "week" ? week : month_
    }

    Component {
        id: next
        Item {
            readonly property var event: calendar.coming[0] ?? null
            Label { text: "Next"; color: Theme.dimmed }
            Column {
                visible: parent.event !== null
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                spacing: Theme.widgetGap / 4
                Label {
                    width: parent.width
                    text: parent.parent.event?.title ?? ""
                    font { pixelSize: Theme.largeFontSize; weight: Theme.strongWeight }
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
                Label {
                    readonly property var event: parent.parent.event
                    width: parent.width
                    text: event ? event.when + (event.left ? ", " + event.left : "") : ""
                    color: Theme.dimmed
                    elide: Text.ElideRight
                }
            }
            Label {
                visible: parent.event === null
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                text: Agenda.configured ? Agenda.absence : "No calendar added"
                color: Theme.dimmed
                wrapMode: Text.Wrap
            }
        }
    }

    component WeekDays: Row {
        id: names
        Repeater {
            model: 7
            Label {
                required property int index
                width: names.width / 7
                horizontalAlignment: Text.AlignHCenter
                text: Days.short((Days.first + index) % 7)
                color: Theme.dimmed
            }
        }
    }
    component Coming: Column {
        visible: Agenda.configured
        spacing: Theme.widgetGap / 2
        Repeater {
            model: calendar.coming
            EventLine {
                required property var modelData
                width: parent.width
                when: modelData.when
                title: modelData.title
            }
        }
        Label { visible: calendar.coming.length === 0; text: Agenda.absence; color: Theme.dimmed }
    }
    component Dates: Grid {
        id: dates
        property real rowHeight: 28
        columns: 7
        Repeater {
            model: calendar.days
            DayCell {
                required property int index
                day: Days.add(calendar.firstDay, index)
                today: Days.same(day, calendar.today)
                faint: calendar.version === "month" && day.getMonth() !== calendar.month.getMonth()
                marked: calendar.marks[index] ?? false
                // No last row when it is all next month
                visible: index < 7 || calendar.version !== "month" || Days.add(calendar.firstDay, index - index % 7).getMonth() === calendar.month.getMonth()
                width: dates.width / 7
                height: dates.rowHeight
            }
        }
    }

    Component {
        id: week
        Item {
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.widgetGap / 2
                WeekDays { width: parent.width }
                Dates { width: parent.width }
                Coming { width: parent.width; topPadding: Theme.widgetGap / 4 }
            }
        }
    }

    Component {
        id: month_
        Item {
            Label {
                id: title
                text: Days.monthTitle(calendar.month)
                font { pixelSize: Theme.largeFontSize; weight: Theme.strongWeight }
            }
            Column {
                id: grid
                anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: Theme.widgetGap }
                spacing: Theme.widgetGap / 2
                WeekDays { id: header; width: parent.width }
                Dates {   // as tall as there is room for, up to square
                    readonly property int before: (calendar.month.getDay() - Days.first + 7) % 7   // empty, in the first week
                    readonly property int days: new Date(calendar.month.getFullYear(), calendar.month.getMonth() + 1, 0).getDate()
                    readonly property int rows: Math.ceil((before + days) / 7)
                    readonly property real room: parent.parent.height - grid.y - header.height - grid.spacing
                        - (Agenda.configured ? foot.height + Theme.widgetGap / 2 : 0)
                    width: parent.width
                    rowHeight: Math.min(width / 7, room / rows)
                }
            }
            Coming { id: foot; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
        }
    }
}
