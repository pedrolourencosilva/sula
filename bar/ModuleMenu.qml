import QtQuick
import QtQuick.Layouts
import qs.common

// The settings of one piece of the bar, in a menu that hangs from it while the bar is edited.
Item {
    id: menu
    property string key: ""   // which piece, taken as the menu is made: it keeps it while it fades
    // CPU and graphics are read while this menu is up, shown or not: switching one on then brings it
    // at once, number and all.
    property var reading: []
    Component.onCompleted: {
        key = Arrange.selected;
        if (key === "stats") reading = [Sensors.acquire("cpu"), Sensors.acquire("gpu")];
    }
    Component.onDestruction: { for (const release of reading) release(); }

    // [icon, name, option of ModuleOptions]
    readonly property var all: ({
        media: [[Icons.text, "Artist with the song", "showArtist"]],
        clock: [[Icons.calculate, "Date", "showDate"], [Icons.sleep, "12-hour clock", "twelveHour"]],
        weather: [[Icons.temperature, "Fahrenheit", "fahrenheit"]],
        stats: [[Icons.widgets, "Memory", "showMemory"], [Icons.cpu, "CPU", "showCpu"],
            ...(ModuleOptions.statsAvailable.showGpu ? [[Icons.gpu, "GPU", "showGpu"]] : []),
            ...(ModuleOptions.statsAvailable.showTemperature ? [[Icons.temperature, "Temperature", "showTemperature"]] : [])],
        network: [[Icons.text, "Wi-Fi name", "showWifiName"]],
        sound: [[Icons.text, "Volume number", "showVolumeNumber"]],
        battery: [[Icons.text, "Percentage", "showBatteryPercentage"]]
    })
    function isOn(option) {
        return option in ModuleOptions.statsAvailable ? ModuleOptions.statsShown[option] : ModuleOptions[option];
    }

    signal removed()
    implicitWidth: 260
    implicitHeight: column.implicitHeight + 20

    ColumnLayout {
        id: column
        x: 16
        y: 10
        width: parent.width - 32
        spacing: 0
        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            text: Arrange.names[menu.key] ?? ""
            font.weight: Theme.strongWeight
        }
        Repeater {
            model: menu.all[menu.key] ?? []
            MenuRow {
                id: line
                required property var modelData
                icon: modelData[0]
                text: modelData[1]
                tapSound: false
                onChosen: {
                    const on = !menu.isOn(modelData[2]);
                    if (ModuleOptions.set(modelData[2], on)) Cove.toggle(on);
                }
                Switch {
                    anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                    on: menu.isOn(line.modelData[2])
                }
            }
        }
        MenuRow {
            Layout.topMargin: Theme.sectionGap - 2
            icon: Icons.close
            text: "Remove from the bar"
            onChosen: menu.removed()
        }
    }
}
