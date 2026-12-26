import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// A month, the next event, and all the events of a day on request. With no calendar, a line that adds one.
Item {
    id: menu

    implicitWidth: 284
    implicitHeight: column.implicitHeight + 24

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date now: clock.date
    readonly property date today: Days.startOf(now)

    property date month: new Date(now.getFullYear(), now.getMonth(), 1)   // the one shown
    property date selected: today
    property bool dayOpen: false

    readonly property date firstCell: Days.weekOf(month)
    readonly property var dayEvents: Agenda.between(selected, Days.add(selected, 1))
    readonly property var next: Days.upcoming(now)[0] ?? null

    Component.onCompleted: Agenda.refresh()

    function show(year, monthIndex) {
        const wanted = new Date(year, monthIndex, 1);
        if (wanted.getTime() === month.getTime()) return;
        turn.direction = wanted > month ? 1 : -1;
        turn.quick = turn.running;   // several in a row: each is there before the next
        leaving = month;
        month = wanted;
        turn.value = 0;
        turn.velocity = 0;
        turn.start();
    }
    function turnPage(by) { step(by); }   // the arrows, with nothing picked (MenuKeys)
    function step(n) { show(month.getFullYear(), month.getMonth() + n); }

    function pick(day) {
        const opening = !dayOpen;
        dayOpen = !(dayOpen && Days.same(day, selected));
        selected = Days.startOf(day);
        show(day.getFullYear(), day.getMonth());
        if (opening && dayOpen) pill.jump();   // comes out of the clicked day, not from where it was
    }

    // The new month slides in from the side it comes from, and the one before leaves by the other.
    property var leaving: null
    QuickSpring { id: turn; property int direction: 1; target: 1; onRunningChanged: if (!running) menu.leaving = null }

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
                text: Days.monthTitle(menu.month)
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
                model: Array.from({ length: 7 }, (_, i) => (Days.first + i) % 7)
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
            scale: Math.max(0, grow.grown())
            opacity: grow.veil()
            Spring { id: slideX; moves: true; target: pill.wantX }
            Spring { id: slideY; moves: true; target: pill.wantY }
            Spring { id: grow; target: menu.dayOpen && pill.inView ? 1 : 0 }
          }

          Loader {
            active: menu.leaving !== null
            opacity: Math.max(0, 1 - 1.6 * turn.value)   // most of it goes first, as in Crossfade
            enabled: false
            sourceComponent: Month { month: menu.leaving ?? menu.month }
            transform: Translate { x: -turn.still(0) * 24 * turn.direction }
          }
          Month {
            id: grid
            month: menu.month
            opacity: Math.max(0, Math.min(1, 1.6 * turn.value - 0.6))
            transform: Translate { x: (1 - turn.still(1)) * 24 * turn.direction }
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

        MenuRow {
            visible: !Agenda.configured
            Layout.topMargin: Theme.sectionGap - 8
            icon: Icons.calendar
            text: "Add a calendar…"
            onChosen: {
                Menus.host?.close();
                Settings.show({ id: "Add a calendar", page: "general", card: "Calendars", unfold: "Add a calendar", genericName: "General" });
            }
        }

        // --- next event ---
        Item {
            id: nextRow
            visible: Agenda.configured
            Layout.fillWidth: true
            Layout.topMargin: Theme.sectionGap - 8
            // For the arrows (MenuKeys): it unfolds the day, as a line with an arrow
            property bool picked: false
            readonly property bool takesKeys: menu.next !== null || menu.dayOpen
            readonly property bool arrow: true
            readonly property bool turned: menu.dayOpen
            function press() { nextMouse.toggle(); }
            implicitHeight: Math.max(28, nextLine.visible ? nextLine.implicitHeight + 10 : 0)

            Rectangle {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                radius: 7
                color: Theme.highlight
                opacity: rowGlow.value
                QuickSpring { id: rowGlow; quick: true; target: nextMouse.containsMouse && !Menus.keyed && menu.next || nextRow.picked ? 1 : 0 }
            }
            EventLine {
                id: nextLine
                stacks: true
                visible: menu.next !== null
                anchors { left: parent.left; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                when: menu.next ? Days.when(menu.next, menu.now) : ""
                title: menu.next?.title ?? ""
                glow: rowGlow.value
            }
            Label {
                visible: menu.next === null
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.dimmed
                text: Agenda.absence
            }
            Label {
                visible: menu.next !== null
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                text: "›"
                color: BarTone.lit(rowGlow.value)
                rotation: arrowTurn.value
                Spring { id: arrowTurn; moves: true; target: menu.dayOpen ? 90 : 0 }
            }
            MouseArea {
                id: nextMouse
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                hoverEnabled: true
                onClicked: toggle()
                function toggle() {
                    if (menu.dayOpen || menu.next) Cove.tap();
                    if (menu.dayOpen) menu.dayOpen = false;
                    else if (menu.next) menu.pick(menu.next.start);
                }
            }
        }

        // --- all the events of a day ---
        Unfold {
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
    }

    component Month: Grid {
        id: sheet
        required property date month
        readonly property date first: Days.weekOf(month)
        readonly property var events: Agenda.between(first, Days.add(first, 42))
        columns: 7
        Repeater {
            model: 42
            DayCell {
                id: cell
                required property int index
                readonly property bool isSelected: menu.dayOpen && Days.same(day, menu.selected)
                day: Days.add(sheet.first, index)
                today: Days.same(day, menu.today)
                faint: day.getMonth() !== sheet.month.getMonth()
                marked: Days.marked(sheet.events, day)
                glow: hover.value
                Spring { id: hover; target: cellMouse.containsMouse && Agenda.configured && !cell.isSelected ? 1 : 0 }

                // No last row when it is all next month.
                visible: index < 7 || Days.add(sheet.first, index - index % 7).getMonth() === sheet.month.getMonth()
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (Agenda.configured) { Cove.tap(); menu.pick(cell.day); }
                }
            }
        }
    }
    component Arrow: Label {
        id: arrow
        signal clicked()
        font.pixelSize: Theme.largeFontSize
        color: BarTone.lit(lit.value)
        horizontalAlignment: Text.AlignHCenter
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        Spring { id: lit; target: arrowMouse.containsMouse ? 1 : 0 }
        MouseArea { id: arrowMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { Cove.tap(); arrow.clicked(); } }
    }
}
