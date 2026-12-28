import QtQuick
import qs.common
import qs.services

// The weather on the desktop: "now", now and the next "hours", the next "days", or "all" of it.
Item {
    id: weather
    required property string version
    required property bool covered

    // Covered, it stays as it was. Among the widgets to add, with nothing asked yet, an example.
    readonly property string found: covered ? "" : JSON.stringify(Weather.known ? {
        icon: Weather.icon(Weather.now.code, Weather.now.day), degrees: Weather.degrees(Weather.now.temperature),
        words: Weather.words(Weather.now.code), name: Weather.name, old: Weather.old,
        hours: Weather.hours.slice(1, 7).map(one => ({ name: Weather.hourName(one.at), icon: Weather.icon(one.code, one.day), degrees: Weather.degrees(one.temperature) })),
        days: Weather.days.slice(1, 5).map(one => ({ name: Weather.dayName(one.at), icon: Weather.icon(one.code, true), degrees: Weather.degrees(one.low) + " / " + Weather.degrees(one.high) }))
    } : Weather.wanted ? {
        icon: Weather.placeless ? Icons.place : Icons.cloud, degrees: "", words: Weather.placeless ? "Choose a city" : Weather.error !== "" ? "No connection" : "Loading…",
        name: Weather.name, old: true, hours: [], days: []
    } : {
        icon: Icons.partlyCloudy, degrees: Weather.degrees(18), words: "Partly cloudy", name: "City", old: false,
        hours: [15, 16, 17, 18, 19, 20].map((hour, i) => ({ name: String(hour), icon: [Icons.sunny, Icons.sunny, Icons.partlyCloudy, Icons.partlyCloudy, Icons.cloud, Icons.sleep][i], degrees: Weather.degrees(18 - i) })),
        days: [1, 2, 3, 4].map(i => ({ name: Days.names.dayName(i, Locale.LongFormat), icon: [Icons.sunny, Icons.partlyCloudy, Icons.rain, Icons.cloud][i - 1], degrees: Weather.degrees(9 + i % 2) + " / " + Weather.degrees(17 - i % 3) }))
    })
    property var told: ({ icon: Icons.cloud, degrees: "", words: "", name: "", old: true, hours: [], days: [] })
    onFoundChanged: read()
    Component.onCompleted: read()
    function read() { if (found !== "") told = JSON.parse(found); }
    readonly property color ink: told.old ? Theme.dimmed : Theme.text

    Loader {
        anchors { fill: parent; margins: Theme.widgetGap }
        // With no days to show, the line on top says why
        sourceComponent: weather.version === "days" && weather.told.days.length === 0 ? hours : ({ now, hours, days, all })[weather.version] ?? null
    }

    component Degrees: Label {
        id: number
        leftPadding: -shape.tightBoundingRect.x   // the first digit starts where the text under it does
        TextMetrics { id: shape; font: number.font; text: weather.told.degrees }
        text: weather.told.degrees
        color: weather.ink
        font { pixelSize: Theme.widgetDigits; weight: Theme.strongWeight }
        height: 0.8 * Theme.widgetDigits
        verticalAlignment: Text.AlignVCenter
    }
    component Top: Item {   // now, in a line
        height: 0.8 * Theme.widgetDigits
        Degrees { id: big }
        Column {
            anchors { left: big.right; right: sky.left; leftMargin: weather.told.degrees === "" ? 0 : Theme.widgetGap; rightMargin: Theme.widgetGap / 2; verticalCenter: parent.verticalCenter }
            Label { width: parent.width; text: weather.told.words; elide: Text.ElideRight }
            Label { visible: text !== ""; width: parent.width; text: weather.told.name; color: Theme.dimmed; elide: Text.ElideRight }
        }
        Icon { id: sky; anchors { right: parent.right; verticalCenter: parent.verticalCenter } path: weather.told.icon; size: Theme.largeIconSize; color: weather.ink }
    }
    component Hours: Row {
        id: row
        Repeater {
            model: weather.told.hours
            Column {
                required property var modelData
                width: row.width / 6
                spacing: 5
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; color: Theme.dimmed }
                Icon { anchors.horizontalCenter: parent.horizontalCenter; path: modelData.icon }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.degrees }
            }
        }
    }
    // Not "Days": that would hide the service of that name in this file
    component DayList: Column {
        id: list
        property real line: Theme.menuRowHeight
        Repeater {
            model: weather.told.days
            Item {
                required property var modelData
                width: list.width
                height: list.line
                Icon { id: symbol; anchors.verticalCenter: parent.verticalCenter; path: modelData.icon }
                Label { anchors { left: symbol.right; leftMargin: 10; verticalCenter: parent.verticalCenter } text: modelData.name }
                Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: modelData.degrees; color: Theme.dimmed }
            }
        }
    }

    Component {
        id: now
        Item {
            Icon { path: weather.told.icon; size: Theme.largeIconSize; color: weather.ink }
            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                spacing: Theme.widgetGap / 2
                Degrees {}
                Label { width: parent.width; text: weather.told.words; color: Theme.dimmed; elide: Text.ElideRight }
            }
        }
    }
    Component {
        id: hours
        Item {
            Top { width: parent.width }
            Hours { anchors.bottom: parent.bottom; width: parent.width }
        }
    }
    Component {
        id: days
        Item { DayList { width: parent.width; line: parent.height / 4 } }
    }
    Component {
        id: all
        Item {
            Top { id: top; width: parent.width }
            Hours { id: next; width: parent.width; y: top.height + (parent.height - top.height - height - rest.height) / 2 }
            DayList { id: rest; width: parent.width; anchors.bottom: parent.bottom; line: 1.15 * Theme.menuRowHeight }
        }
    }
}
