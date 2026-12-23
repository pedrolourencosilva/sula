import QtQuick
import qs.common

// What a widget shows, without its plate.
Loader {
    id: face
    required property var widget
    required property date now
    required property bool covered   // nothing in it changes
    property bool joined: false

    active: widget !== null
    sourceComponent: ({ clock, calendar, music, system, weather })[widget?.kind] ?? null
    Component { id: clock; WidgetClock { version: face.widget?.version ?? ""; wide: face.widget?.size === "wide"; now: face.now } }
    Component { id: calendar; WidgetCalendar { version: face.widget?.version ?? ""; now: face.now; covered: face.covered } }
    Component { id: music; WidgetMusic { version: face.widget?.version ?? ""; large: face.widget?.size === "large"; covered: face.covered; joined: face.joined } }
    Component { id: system; WidgetSystem { version: face.widget?.version ?? ""; value: face.widget?.value ?? "cpu"; covered: face.covered } }
    Component { id: weather; WidgetWeather { version: face.widget?.version ?? ""; covered: face.covered } }
}
