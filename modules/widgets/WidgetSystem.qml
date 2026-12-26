import QtQuick
import qs.common
import qs.services

// The computer on the desktop, in numbers: "one" of them, "four", or a "list". What it does not have is left out.
Item {
    id: system
    required property string version
    required property string value   // which, with "one"
    required property bool covered

    readonly property var about: ({
        cpu: { name: "CPU", brief: "CPU", icon: Icons.cpu, glyph: "" },
        gpu: { name: "GPU", brief: "GPU", icon: Icons.gpu, glyph: "" },
        temperature: { name: "Temperature", brief: "Temp", icon: Icons.temperature, glyph: "" },
        memory: { name: "Memory", brief: "Memory", icon: "", glyph: "􀫦" }
    })
    readonly property var available: ["cpu", "gpu", "temperature", "memory"].filter(name =>
        name === "gpu" ? Sensors.gpuAvailable : name === "temperature" ? Sensors.temperatureAvailable : true)

    // CPU and graphics are read only for a number in sight. Covered, all stay as they were.
    function wants(name) { return !covered && available.includes(name) && (version !== "one" || value === name); }
    Loader { active: system.wants("cpu"); sourceComponent: Subscription { metric: "cpu" } }
    Loader { active: system.wants("gpu"); sourceComponent: Subscription { metric: "gpu" } }
    component Subscription: Item {
        required property string metric
        property var release: null
        Component.onCompleted: release = Sensors.acquire(metric)
        Component.onDestruction: release?.()
    }

    property var numbers: ({})
    readonly property string found: covered ? "" : JSON.stringify({
        cpu: Sensors.cpuPercent < 0 ? undefined : Sensors.cpuPercent + "%",
        gpu: Sensors.gpuPercent < 0 ? undefined : Sensors.gpuPercent + "%",
        temperature: Sensors.temperatureAvailable ? Sensors.degrees + "°" : undefined,
        memory: !Sensors.memoryAvailable ? undefined
            : version === "list" ? Sensors.usedGib.toFixed(1) + " of " + Sensors.totalGib.toFixed(1) + " GiB"
            : Math.floor(100 * Sensors.usedGib / Sensors.totalGib) + "%",
        hot: Sensors.degrees >= 90,
        full: Sensors.memoryAvailable && Sensors.usedGib > 0.95 * Sensors.totalGib
    })
    // The files are read together and arrive one by one: drawn once for all of them
    onFoundChanged: together.start()
    Timer { id: together; interval: 100; onTriggered: system.read() }
    Component.onCompleted: read()
    // A number not known yet, just back in sight, keeps the one before
    function read() { if (found !== "") numbers = Object.assign({}, numbers, JSON.parse(found)); }
    function alert(name) { return name === "temperature" ? numbers.hot === true : name === "memory" && numbers.full === true; }

    Loader {
        anchors { fill: parent; margins: Theme.widgetGap }
        sourceComponent: system.version === "one" ? one : system.version === "four" ? four : list
    }

    component Symbol: Item {
        required property string name
        property int size: Theme.iconSize
        property color color: Theme.text
        width: size
        height: size
        anchors.alignWhenCentered: false
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: path !== ""; path: system.about[parent.name].icon; size: parent.size; color: parent.color }
        Label { anchors.centerIn: parent; text: system.about[parent.name].glyph; font.pixelSize: Math.round(parent.size * Theme.fontSize / Theme.iconSize); color: parent.color }
    }
    component Number: Label {
        required property string name
        text: system.numbers[name] ?? ""
        color: system.alert(name) ? Theme.alert : Theme.text
        font.weight: Theme.strongWeight
        fontSizeMode: Text.HorizontalFit
    }

    Component {
        id: one
        Item {
            readonly property bool has: system.available.includes(system.value)
            Symbol { name: system.value; size: Theme.largeIconSize }
            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                spacing: Theme.widgetGap / 2
                Number {
                    visible: parent.parent.has
                    name: system.value
                    width: parent.width
                    height: 0.8 * Theme.widgetDigits
                    font.pixelSize: Theme.widgetDigits
                }
                Label { text: system.about[system.value].name; color: Theme.dimmed }
                Label { visible: !parent.parent.has; text: "Not available"; color: Theme.disabled }
            }
        }
    }
    Component {
        id: four
        Item {
            Grid {
                id: grid
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                columns: 2
                columnSpacing: Theme.widgetGap / 2
                rowSpacing: Theme.widgetGap
                Repeater {
                    model: system.available
                    Column {
                        id: cell
                        required property string modelData
                        width: (grid.width - grid.columnSpacing) / 2
                        Row {
                            spacing: Theme.widgetGap / 4
                            Symbol { name: cell.modelData; size: Theme.smallIconSize; color: Theme.dimmed; anchors.verticalCenter: parent.verticalCenter }
                            Label {
                                width: Math.min(implicitWidth, cell.width - Theme.smallIconSize - parent.spacing)   // larger text
                                fontSizeMode: Text.HorizontalFit
                                text: system.about[cell.modelData].brief
                                color: Theme.dimmed
                            }
                        }
                        Number { name: cell.modelData; width: parent.width; font.pixelSize: Theme.widgetSmallDigits }
                    }
                }
            }
        }
    }
    Component {
        id: list
        Item {
            id: lines
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                Repeater {
                    model: system.available
                    Item {
                        id: line
                        required property string modelData
                        width: parent.width
                        height: lines.height / 4   // as if all four were there
                        Symbol { id: symbol; name: line.modelData; anchors.verticalCenter: parent.verticalCenter }
                        Label {
                            anchors { left: symbol.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: system.about[line.modelData].name
                        }
                        Label {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: system.numbers[line.modelData] ?? ""
                            color: system.alert(line.modelData) ? Theme.alert : Theme.dimmed
                        }
                    }
                }
            }
        }
    }
}
