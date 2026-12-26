import QtQuick
import qs.common
import qs.modules.menus
import qs.services
import qs.common.state

// The weather now: the sky and the temperature.
BarItem {
    id: item
    required property MenuHost menus
    readonly property bool known: Weather.known

    icon: known ? Weather.icon(Weather.now.code, Weather.now.day) : Weather.placeless ? Icons.place : Icons.cloud
    text: known ? Weather.degrees(Weather.now.temperature) : ""
    color: known && !Weather.old ? ink : dimmedInk
    tooltip: known ? Weather.words(Weather.now.code) + ", " + Weather.name : Weather.placeless ? "Choose a city" : ""
    active: menus.openItem === item
    onLeftPressed: menus.prepare(item, weatherMenu)
    onLeftClicked: menus.toggle(item, weatherMenu)
    Component { id: weatherMenu; WeatherMenu {} }
    Connections {
        target: Menus
        function onAsked(name) { item.menus.answer(name, "weather", item, weatherMenu); }
        function onSought(ask) { item.menus.offer(ask, "weather", item, weatherMenu); }
    }
}
