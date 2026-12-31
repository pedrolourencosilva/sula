import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Now, the next hours and the next days; and where, which can be written here.
Item {
    id: menu
    property bool choosing: Weather.placeless
    readonly property bool wantsKeyboard: choosing   // read by MenuHost
    // Kept while another place is asked for: the menu would empty and fill again.
    property var hours: []
    property var days: []
    property var now: null
    function take() {
        if (!Weather.known) return;
        now = Weather.now;
        hours = Weather.hours.slice(1, 1 + columns);
        days = Weather.days.slice(0, 6);
    }
    readonly property int columns: 6
    // Of the place before, faint, until the new one is known.
    readonly property real strength: Math.max(0, Math.min(1, fresh.value))
    Spring { id: fresh; target: Weather.known || menu.now === null ? 1 : 0.4 }

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        ends: {
            const now = Theme.menuRowHeight, soon = now + (hourly.visible ? from(Theme.sectionGap + 4) + hourly.height : 0);
            const later = soon + (daily.visible ? from(Theme.sectionGap + 4) + daily.height : 0);
            return [now, soon, later, later + gap + Theme.menuRowHeight + where.shown + late.shown];
        }
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: { take(); Weather.retry(); }
    Component.onDestruction: Weather.find("")
    Connections { target: Weather; function onNowChanged() { menu.take(); } function onHoursChanged() { menu.take(); } }

    function since(minutes) {
        return minutes < 1 ? "Just now" : minutes < 60 ? minutes + " min ago" : minutes < 1440 ? Math.floor(minutes / 60) + " h ago"
            : Math.floor(minutes / 1440) + " d ago";
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        MenuRow {
            clickable: false
            opacity: menu.strength
            icon: menu.now ? Weather.icon(menu.now.code, menu.now.day) : Icons.cloud
            text: menu.now ? Weather.words(menu.now.code) : Weather.placeless ? "Where are you?" : Weather.error !== "" ? "No connection" : "Loading…"
            status: !menu.now ? "" : Weather.degrees(menu.now.temperature)
                + (menu.now.feels === undefined || Weather.degrees(menu.now.feels) === Weather.degrees(menu.now.temperature) ? ""
                    : ", feels " + Weather.degrees(menu.now.feels))
        }

        Row {   // the next hours
            id: hourly
            visible: menu.hours.length > 0
            opacity: menu.strength
            Layout.topMargin: sections.from(Theme.sectionGap + 4)
            Layout.fillWidth: true
            Repeater {
                model: menu.hours
                Column {
                    required property var modelData
                    width: column.width / menu.columns
                    spacing: 5
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.hourName(modelData.at); color: Theme.dimmed }
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; path: Weather.icon(modelData.code, modelData.day) }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: Weather.degrees(modelData.temperature) }
                }
            }
        }

        ColumnLayout {   // today and the next days
            id: daily
            visible: menu.days.length > 0
            opacity: menu.strength
            Layout.topMargin: sections.from(Theme.sectionGap + 4)
            spacing: 0
            Repeater {
                model: menu.days
                MenuRow {
                    required property var modelData
                    clickable: false
                    icon: Weather.icon(modelData.code, true)
                    text: Weather.dayName(modelData.at)
                    status: Weather.degrees(modelData.low) + " / " + Weather.degrees(modelData.high)
                }
            }
        }

        MenuRow {   // where
            Layout.topMargin: sections.gap
            icon: Icons.place
            text: Weather.name || "City"
            status: Weather.place || Weather.name === "" ? "" : "Time zone"
            arrow: true
            turned: menu.choosing
            onChosen: menu.choosing = !menu.choosing
        }
        Unfold {
            id: where
            open: menu.choosing
            contentHeight: answers.y + answers.implicitHeight

            Rectangle {
                id: box
                x: 8 + Theme.menuIndent - 8
                y: 1
                width: parent.width - x
                height: Theme.menuRowHeight - 2
                radius: 7
                color: Theme.highlight
                TextInput {
                    id: input
                    anchors { left: parent.left; right: wheel.left; leftMargin: 8; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    clip: text !== ""
                    enabled: menu.choosing
                    focus: menu.choosing
                    onFocusChanged: if (focus) forceActiveFocus()
                    color: Theme.text
                    selectionColor: Theme.highlight
                    selectedTextColor: Theme.text
                    renderType: TextInput.CurveRendering
                    font { family: Theme.fontFamily; pixelSize: Theme.fontSize; weight: Theme.normalWeight; variableAxes: TextLine.usual }
                    cursorDelegate: TextCursor { field: input; visible: field.activeFocus }
                    property int written: 0   // its length at the last edit, to tell deleting from writing
                    onTextEdited: { Cove.typed(text.length < written); written = text.length; pause.restart(); }
                    onAccepted: {
                        if (Weather.found?.length > 0 && !pause.running && !Weather.searching) menu.pick(Weather.found[0]);
                        else { pause.stop(); Weather.find(text); }
                    }
                    Keys.onEscapePressed: menu.choosing = false
                    // Not at each letter: what is written goes to the service.
                    Timer { id: pause; interval: 500; onTriggered: Weather.find(input.text) }
                }
                Label {
                    visible: input.text === ""
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }   // where what is written will be
                    text: "Search for a city"
                    color: Theme.dimmed
                }
                Wheel {
                    id: wheel
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    turning: Weather.searching
                }
            }
            ColumnLayout {
                id: answers
                x: 8 + Theme.menuIndent
                y: Theme.menuRowHeight
                width: parent.width - x - 8
                spacing: 0
                Label {
                    visible: Weather.problem !== ""
                    Layout.preferredHeight: Theme.menuRowHeight
                    text: Weather.problem
                    color: Theme.dimmed
                }
                Repeater {
                    model: Weather.found ?? []
                    MenuRow {
                        required property var modelData
                        text: modelData.name
                        status: [modelData.region, modelData.country].filter(Boolean).join(", ")
                        closes: true
                        onChosen: menu.pick(modelData)
                    }
                }
                MenuRow {
                    visible: Weather.place !== null
                    text: "Use the time zone"
                    color: Theme.dimmed
                    closes: true
                    onChosen: menu.pick(null)
                }
            }
        }

        Unfold {   // only when it may no longer be right
            id: late
            transform: Translate { y: where.offset }
            open: Weather.askedAt > 0 && (Weather.old || Weather.error !== "")
            contentHeight: Theme.menuRowHeight
            MenuRow {
                x: 8
                width: parent.width - 16
                clickable: false
                icon: Icons.offline
                text: Weather.error === "network" ? "No connection" : "Last updated"
                status: menu.since(Weather.age)
            }
        }
    }
    function pick(place) {
        Weather.choose(place);
        choosing = false;
        input.text = "";
        Weather.find("");
    }
}
