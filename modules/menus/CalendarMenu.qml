import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// A month, the next event, and all the events of a day on request. With no calendar, a line that adds one.
Item {
    id: menu

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        tail: 14
        ends: {
            const month = gridBox.y + gridBox.height;
            return [month, month + from(Theme.sectionGap - 8) + (nextRow.visible ? nextRow.height : Theme.menuRowHeight) + dayList.shown];
        }
    }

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
        const next = sheet + (wanted > month ? 1 : -1);
        sheets = Object.assign({}, sheets, { [next]: wanted });
        month = wanted;
        sheet = next;
    }
    function turnPage(by) { step(by); }   // the arrows, with nothing picked (MenuKeys)
    function step(n) { show(month.getFullYear(), month.getMonth() + n); }

    function pick(day) {
        dayOpen = !(dayOpen && Days.same(day, selected));
        selected = Days.startOf(day);
        show(day.getFullYear(), day.getMonth());
    }

    // The months are sheets side by side, and one spring goes along them: a new month slides in from the side it comes
    // from, and the one before leaves by the other. Several in a row only move the end further away: the spring goes on
    // from where it is, through those in between, and turns back halfway in the same way.
    property var sheets: ({ 0: month })   // the month of each sheet; a jump of many months is one sheet too
    property int sheet: 0                 // the one shown, or on its way
    Spring { id: turn; target: menu.sheet; onRunningChanged: if (running) other.active = true }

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
                    text: Days.names.dayName(modelData, Locale.NarrowFormat)
                    color: Theme.dimmed
                }
            }
        }

        Item {
          id: gridBox
          implicitWidth: grid.implicitWidth
          implicitHeight: grid.implicitHeight

          // Two are enough: the spring is always between one sheet and the next, and each takes every other one.
          Month { id: grid; parity: 0 }
          Loader { id: other; active: false; sourceComponent: Month { parity: 1 } }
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

        MenuRow {
            visible: !Agenda.configured
            Layout.topMargin: sections.from(Theme.sectionGap - 8)
            icon: Icons.calendar
            text: "Add a calendar…"
            closes: true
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
            Layout.topMargin: sections.from(Theme.sectionGap - 8)
            // For the arrows (MenuKeys): it unfolds the day, as a line with an arrow
            property bool picked: false
            readonly property bool takesKeys: menu.next !== null || menu.dayOpen
            readonly property bool arrow: true
            readonly property bool turned: menu.dayOpen
            function press() { nextMouse.toggle(); }
            implicitHeight: Math.max(28, nextLine.visible ? nextLine.implicitHeight + 10 : 0)

            SelectionBox {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                radius: 7
                opacity: rowGlow.value
                QuickSpring { id: rowGlow; atOnce: true; target: nextMouse.containsMouse && !Menus.keyed && menu.next || nextRow.picked ? 1 : 0 }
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
                MenuSpring { id: arrowTurn; moves: true; target: menu.dayOpen ? 90 : 0 }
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
                    text: Days.names.dayName(menu.selected.getDay()) + ", " + menu.selected.getDate()
                        + " " + Days.names.monthName(menu.selected.getMonth())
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

    component Month: Item {
        id: page
        required property int parity
        readonly property int before: Math.floor(turn.value)
        readonly property int index: Math.abs(before % 2) === parity ? before : before + 1
        readonly property real away: index - turn.value   // from -1 to 1; 0 is in its place
        readonly property var wanted: menu.sheets[index]
        onWantedChanged: if (wanted) month = wanted   // with none it keeps the last, unseen
        Component.onCompleted: month = wanted ?? menu.month
        property date month
        readonly property date first: Days.weekOf(month)
        readonly property var events: Agenda.between(first, Days.add(first, 42))
        enabled: index === menu.sheet
        opacity: Math.max(0, 1 - 1.6 * Math.abs(away))   // most of the one before goes first, as in Crossfade
        visible: opacity > 0
        transform: Translate { x: Accessibility.reduceMotion ? 0 : page.away * 24 }
        implicitWidth: days.implicitWidth
        implicitHeight: days.implicitHeight

        // The chosen day: one circle that slides from day to day, and grows out of / shrinks into it. It goes with its month.
        Rectangle {
            id: pill
            readonly property int index: Math.round((menu.selected.getTime() - page.first.getTime()) / 86400000)
            readonly property bool inView: index >= 0 && index < 42
            property date of: page.month
            function place() {
                if (index < 0 || index >= 42) return;   // `inView` may still be the one before
                slideX.target = (index % 7) * 36 + 4;
                slideY.target = Math.floor(index / 7) * 32 + 2;
                if (grow.value < 0.01 || !Days.same(of, page.month)) { slideX.snap(); slideY.snap(); }   // from another day of this month only
                of = page.month;
            }
            onIndexChanged: place()
            Component.onCompleted: { of = page.month; place(); slideX.snap(); slideY.snap(); }
            x: slideX.value
            y: slideY.value
            width: 28; height: 28; radius: 14
            color: Theme.highlight
            visible: inView && grow.value > 0.01
            scale: Math.max(0, grow.grown())
            opacity: grow.veil()
            Spring { id: slideX; moves: true }
            Spring { id: slideY; moves: true }
            MenuSpring { id: grow; target: menu.dayOpen ? 1 : 0 }
        }
        Grid {
          id: days
          columns: 7
          Repeater {
              model: 42   // always six weeks: what is under them keeps its place from month to month
              DayCell {
                  id: cell
                  required property int index
                  readonly property bool isSelected: menu.dayOpen && Days.same(day, menu.selected)
                  day: Days.add(page.first, index)
                  today: Days.same(day, menu.today)
                  faint: day.getMonth() !== page.month.getMonth()
                  marked: Days.marked(page.events, day)
                  glow: hover.value
                  QuickSpring { id: hover; atOnce: true; target: cellMouse.containsMouse && Agenda.configured && !cell.isSelected ? 1 : 0 }

                  MouseArea {
                      id: cellMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      onClicked: if (Agenda.configured) { Cove.tap(); menu.pick(cell.day); }
                  }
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
        QuickSpring { id: lit; quick: true; target: arrowMouse.containsMouse ? 1 : 0 }
        MouseArea { id: arrowMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { Cove.tap(); arrow.clicked(); } }
    }
}
