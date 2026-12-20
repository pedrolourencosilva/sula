import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// A month, the next event, and all the events of a day on request.
Item {
    id: menu

    implicitWidth: 284
    implicitHeight: column.implicitHeight + 24

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date now: clock.date
    readonly property date today: startOf(now)

    property date month: new Date(now.getFullYear(), now.getMonth(), 1)   // the one shown
    property date selected: today
    property bool dayOpen: false

    readonly property int firstDay: Options.calendarFirstWeekday ?? (Qt.locale().firstDayOfWeek % 7)
    readonly property date firstCell: addDays(month, -((month.getDay() - firstDay + 7) % 7))
    readonly property var monthEvents: Agenda.between(firstCell, addDays(firstCell, 42))
    readonly property var dayEvents: Agenda.between(selected, addDays(selected, 1))
    readonly property var next: Agenda.between(now, addDays(now, 60)).find(e => e.start > now) ?? null

    Component.onCompleted: Agenda.refresh()

    function startOf(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
    function addDays(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); }
    function sameDay(a, b) { return startOf(a).getTime() === startOf(b).getTime(); }
    function shortDay(d) { return Qt.locale().dayName(d.getDay(), Locale.ShortFormat).slice(0, 3); }

    function show(year, monthIndex) {
        const wanted = new Date(year, monthIndex, 1);
        if (wanted.getTime() === month.getTime()) return;
        turn.direction = wanted > month ? 1 : -1;
        month = wanted;
        turn.value = 0;
        turn.start();
    }
    function step(n) { show(month.getFullYear(), month.getMonth() + n); }

    function pick(day) {
        const opening = !dayOpen;
        dayOpen = !(dayOpen && sameDay(day, selected));
        selected = startOf(day);
        show(day.getFullYear(), day.getMonth());
        if (opening && dayOpen) pill.jump();   // comes out of the clicked day, not from where it was
    }

    // The new month slides in from the side it comes from.
    Spring { id: turn; property int direction: 1; target: 1 }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            spacing: 0

            Label {
                text: Qt.locale().standaloneMonthName(menu.month.getMonth()) + " " + menu.month.getFullYear()
                font.weight: Theme.strongWeight
                Layout.fillWidth: true
                MouseArea {   // back to today
                    anchors.fill: parent
                    onClicked: { Cove.tap(); menu.show(menu.now.getFullYear(), menu.now.getMonth()); }
                }
            }
            Arrow { text: "‹"; onClicked: menu.step(-1) }
            Arrow { text: "›"; onClicked: menu.step(1) }
        }

        Row {
            Repeater {
                model: Array.from({ length: 7 }, (_, i) => (menu.firstDay + i) % 7)
                Label {
                    required property int modelData
                    width: 36
                    height: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName(modelData, Locale.NarrowFormat)
                    color: Theme.dimmed
                }
            }
        }

        Item {
          id: gridBox
          implicitWidth: grid.implicitWidth
          implicitHeight: grid.implicitHeight
          opacity: Math.max(0, Math.min(1, turn.value))
          transform: Translate { x: (1 - turn.value) * 24 * turn.direction }

          Rectangle {   // the chosen day: one circle that slides from day to day, and grows out of / shrinks into it
            id: pill
            readonly property int index: Math.round((menu.selected.getTime() - menu.firstCell.getTime()) / 86400000)
            readonly property bool inView: index >= 0 && index < 42
            property real wantX: 4
            property real wantY: 2
            function place() { if (inView) { wantX = (index % 7) * 36 + 4; wantY = Math.floor(index / 7) * 32 + 2; } }
            onIndexChanged: place()
            Component.onCompleted: { place(); jump(); }
            function jump() { slideX.snap(); slideY.snap(); }
            x: slideX.value
            y: slideY.value
            width: 28; height: 28; radius: 14
            color: Theme.highlight
            visible: grow.value > 0.01
            scale: Math.max(0, grow.value)
            Spring { id: slideX; target: pill.wantX }
            Spring { id: slideY; target: pill.wantY }
            Spring { id: grow; target: menu.dayOpen && pill.inView ? 1 : 0 }
          }

          Grid {
            id: grid
            columns: 7

            Repeater {
                model: 42
                Item {
                    id: cell
                    required property int index
                    readonly property date day: menu.addDays(menu.firstCell, index)
                    readonly property bool isToday: menu.sameDay(day, menu.today)
                    readonly property bool isSelected: menu.dayOpen && menu.sameDay(day, menu.selected)
                    // Weekly classes would put a dot on every day, so only what does not repeat gets one.
                    readonly property bool marked: menu.monthEvents.some(e =>
                        !e.repeats && e.start < menu.addDays(day, 1) && (e.end > day || e.start >= day))

                    // No last row when it is all next month.
                    visible: index < 7 || menu.addDays(menu.firstCell, index - index % 7).getMonth() === menu.month.getMonth()
                    width: 36
                    height: 32

                    Rectangle {
                        anchors.centerIn: parent
                        width: 28; height: 28; radius: 14
                        color: cell.isToday ? Theme.text : Theme.highlight
                        opacity: cell.isToday ? 1 : glow.value
                        Spring { id: glow; target: cellMouse.containsMouse && Agenda.configured && !cell.isSelected ? 1 : 0 }
                    }
                    Label {
                        anchors.centerIn: parent
                        text: cell.day.getDate()
                        font.weight: cell.isToday ? Theme.strongWeight : Theme.normalWeight
                        color: cell.isToday ? Theme.inverse
                             : cell.day.getMonth() === menu.month.getMonth() ? Theme.text : Theme.disabled
                    }
                    Rectangle {
                        visible: cell.marked
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                        width: 4; height: 4; radius: 2
                        color: cell.isToday ? Theme.inverse : Theme.text
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: if (Agenda.configured) { Cove.tap(); menu.pick(cell.day); }
                    }
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property int accumulated: 0
                onWheel: e => {
                    accumulated += e.angleDelta.y;
                    if (Math.abs(accumulated) < 120) return;
                    menu.step(accumulated > 0 ? -1 : 1);
                    accumulated = 0;
                }
            }
          }
        }

        // --- next event ---
        Item {
            visible: Agenda.configured
            Layout.fillWidth: true
            Layout.topMargin: Theme.sectionGap - 8
            implicitHeight: 28

            Rectangle {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                radius: 7
                color: Theme.highlight
                opacity: rowGlow.value
                Spring { id: rowGlow; target: nextMouse.containsMouse && menu.next ? 1 : 0 }
            }
            EventLine {
                visible: menu.next !== null
                anchors { left: parent.left; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                when: !menu.next ? ""
                    : (menu.sameDay(menu.next.start, menu.now) ? "" : menu.shortDay(menu.next.start)
                        + (menu.next.start - menu.now > 6 * 86400000 ? " " + menu.next.start.getDate() : "") + "  ")
                      + (menu.next.allDay ? "" : Qt.formatTime(menu.next.start, "HH:mm"))
                title: menu.next?.title ?? ""
            }
            Label {
                visible: menu.next === null
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.dimmed
                text: Agenda.loading ? "Loading…" : Agenda.failed ? "Couldn't load events" : "Nothing coming up"
            }
            Label {
                visible: menu.next !== null
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                text: "›"
                color: Theme.dimmed
                rotation: arrowTurn.value
                Spring { id: arrowTurn; target: menu.dayOpen ? 90 : 0 }
            }
            MouseArea {
                id: nextMouse
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                hoverEnabled: true
                onClicked: {
                    if (menu.dayOpen || menu.next) Cove.tap();
                    if (menu.dayOpen) menu.dayOpen = false;
                    else if (menu.next) menu.pick(menu.next.start);
                }
            }
        }

        // --- all the events of a day ---
        Unfold {
            id: dayList
            open: menu.dayOpen
            contentHeight: dayColumn.implicitHeight

            ColumnLayout {
                id: dayColumn
                x: 8
                width: parent.width - 16
                spacing: 6

                Label {
                    Layout.topMargin: Theme.sectionGap - 8
                    text: Qt.locale().dayName(menu.selected.getDay()) + ", " + menu.selected.getDate()
                        + " " + Qt.locale().monthName(menu.selected.getMonth())
                    color: Theme.dimmed
                }
                Repeater {
                    model: menu.dayEvents
                    EventLine {
                        required property var modelData
                        Layout.fillWidth: true
                        when: modelData.allDay ? "" : Qt.formatTime(modelData.start, "HH:mm")
                        title: modelData.title
                        past: !modelData.allDay && modelData.end < menu.now
                    }
                }
                Label {
                    visible: menu.dayEvents.length === 0
                    text: "Nothing this day"
                }
                Item { implicitHeight: 2 }
            }
        }

        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.tune
            text: "Calendar settings"
            transform: Translate { y: dayList.offset }
            onChosen: Settings.showPage("general", "Calendars", menu.QsWindow.window?.screen?.name)
        }
    }

    component EventLine: RowLayout {
        property string when: ""
        property string title: ""
        property bool past: false
        spacing: 10
        Label {
            visible: text !== ""
            text: parent.when
            color: parent.past ? Theme.disabled : Theme.dimmed
        }
        Label {
            text: parent.title
            color: parent.past ? Theme.disabled : Theme.text
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    component Arrow: Label {
        id: arrow
        signal clicked()
        font.pixelSize: Theme.largeFontSize
        color: arrowMouse.containsMouse ? Theme.text : Theme.dimmed
        horizontalAlignment: Text.AlignHCenter
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        MouseArea { id: arrowMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { Cove.tap(); arrow.clicked(); } }
    }
}
