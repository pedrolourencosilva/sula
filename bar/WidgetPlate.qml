import QtQuick
import qs.common

// A widget as it is drawn, with room around it for the shadow: on the desktop (WidgetWindow) and while
// that is edited (EditDesktop).
Item {
    id: plate
    required property var widget
    required property var screen
    required property rect place     // on its screen
    required property date now
    required property bool covered   // nothing in it changes
    property real press: 1           // the scale of what is in it
    readonly property int pad: Theme.smallShadowReach + Theme.smallShadowDrop

    width: place.width + 2 * pad
    height: place.height + 2 * pad

    MenuGlass {
        anchors.fill: parent
        screen: plate.screen
        wallpaper: WallpaperFile.pathFor(plate.screen.name)
        windows: false
        low: true
        detached: true
        offset: plate.pad
        across: plate.place.x - plate.pad
        down: plate.place.y - plate.pad
        l: plate.pad
        r: plate.pad + plate.place.width
        b: plate.place.height
        c: Theme.menuRadius
    }
    Loader {
        x: plate.pad
        y: plate.pad
        width: plate.place.width
        height: plate.place.height
        scale: plate.press
        active: plate.widget !== null
        sourceComponent: ({ clock, calendar, music, system })[plate.widget?.kind] ?? null
    }
    Component { id: clock; WidgetClock { version: plate.widget?.version ?? ""; wide: plate.widget?.size === "wide"; now: plate.now } }
    Component { id: calendar; WidgetCalendar { version: plate.widget?.version ?? ""; now: plate.now; covered: plate.covered } }
    Component { id: music; WidgetMusic { version: plate.widget?.version ?? ""; large: plate.widget?.size === "large"; covered: plate.covered } }
    Component { id: system; WidgetSystem { version: plate.widget?.version ?? ""; value: plate.widget?.value ?? "cpu"; covered: plate.covered } }
}
