import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.common

// Three sections: battery and charge limit, power mode, brightness of the laptop's screen.
Item {
    id: menu

    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool draining: battery.state === UPowerDeviceState.Discharging
    readonly property string stateName: charging ? "Charging"
        : UPower.onBattery ? "On battery"
        : draining ? "Plugged in, draining"   // the charger cannot keep up
        : "Plugged in"
    readonly property real secondsLeft: charging ? battery.timeToFull : draining ? battery.timeToEmpty : 0

    readonly property var limits: [
        { percent: 60, note: "Longest life" },
        { percent: 80, note: "Everyday use" },
        { percent: 100, note: "Full charge" }
    ]
    readonly property var modes: [
        { profile: PowerProfile.PowerSaver, name: "Power saver" },
        { profile: PowerProfile.Balanced, name: "Balanced" },
        { profile: PowerProfile.Performance, name: "Performance" }
    ]

    property bool choosingLimit: false
    property bool choosingMode: false

    implicitWidth: 280
    implicitHeight: column.implicitHeight + 20

    function duration(seconds) {
        const minutes = Math.round(seconds / 60);
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return h === 0 ? m + " min" : m === 0 ? h + " h" : h + " h " + m + " min";
    }

    function setLimit(percent) {
        savedLimit.setText(percent + "\n");   // applied again at boot and on waking
        limitFile.setText(percent + "\n");
        choosingLimit = false;
    }

    // The limit lives in the laptop's firmware. Both writes wait for the disk, so closing
    // the menu right after a click cannot lose them.
    FileView {
        id: limitFile
        path: "/sys/class/power_supply/BAT0/charge_control_end_threshold"
        blockLoading: true
        blockWrites: true
        atomicWrites: false   // /sys files can only be written in place
        onSaved: reload()     // what the firmware really took
        onSaveFailed: reload()
    }
    FileView {
        id: savedLimit
        path: Quickshell.env("HOME") + "/.config/kyma/charge-limit"
        preload: false
        blockWrites: true
    }
    readonly property int limit: Number(limitFile.text())

    // --- brightness ---
    property real maxBrightness: 0    // 0 = not known yet
    property real brightness: 0       // 0 to 1, as shown
    property real wanted: -1          // asked for while brightnessctl was still busy

    function setBrightness(value) {
        brightness = Math.max(0.01, value);   // never fully dark
        if (dim.running) { wanted = brightness; return; }
        dim.command = ["brightnessctl", "-q", "-c", "backlight", "set", Math.round(brightness * 100) + "%"];
        dim.running = true;
    }

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]   // name,class,now,percent,max
        stdout: StdioCollector {
            onStreamFinished: {
                const [name, , now, , max] = text.trim().split(",");
                if (!max) return;
                menu.maxBrightness = Number(max);
                menu.brightness = Number(now) / Number(max);
                brightnessFile.path = "/sys/class/backlight/" + name + "/brightness";
            }
        }
    }
    Process {
        id: dim
        onExited: {
            const value = menu.wanted;
            menu.wanted = -1;
            if (value >= 0) menu.setBrightness(value);
        }
    }
    FileView {   // follows the brightness keys
        id: brightnessFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const now = Number(text());
            if (menu.maxBrightness > 0 && !slider.dragging && !dim.running) menu.brightness = now / menu.maxBrightness;
        }
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        RowLayout {   // battery
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            spacing: 10
            Label { text: menu.stateName; Layout.fillWidth: true }
            Label {
                color: Theme.dimmed
                Layout.rightMargin: 2
                text: (menu.secondsLeft > 0 ? menu.duration(menu.secondsLeft) + (menu.charging ? " to full  " : " left  ") : "")
                    + Math.round(menu.battery.percentage * 100) + "%"
            }
        }

        MenuRow {
            visible: menu.limit > 0
            text: "Charge limit"
            status: menu.limit + "%"
            arrow: true
            turned: menu.choosingLimit
            onChosen: menu.choosingLimit = !menu.choosingLimit
        }
        Unfold {
            id: limitList
            open: menu.choosingLimit
            contentHeight: limitRows.implicitHeight

            ColumnLayout {
                id: limitRows
                x: 8
                width: parent.width - 16
                spacing: 0
                Repeater {
                    model: menu.limits
                    MenuRow {
                        required property var modelData
                        text: modelData.percent + "%"
                        status: modelData.note
                        color: modelData.percent === menu.limit ? Theme.text : Theme.dimmed
                        onChosen: menu.setLimit(modelData.percent)
                    }
                }
            }
        }

        MenuRow {   // power mode
            Layout.topMargin: Theme.sectionGap - 2
            transform: Translate { y: limitList.offset }
            text: "Power mode"
            status: menu.modes.find(m => m.profile === PowerProfiles.profile)?.name ?? ""
            arrow: true
            turned: menu.choosingMode
            onChosen: menu.choosingMode = !menu.choosingMode
        }
        Unfold {
            id: modeList
            transform: Translate { y: limitList.offset }
            open: menu.choosingMode
            contentHeight: modeRows.implicitHeight

            ColumnLayout {
                id: modeRows
                x: 8
                width: parent.width - 16
                spacing: 0
                Repeater {
                    model: menu.modes
                    MenuRow {
                        required property var modelData
                        text: modelData.name
                        color: modelData.profile === PowerProfiles.profile ? Theme.text : Theme.dimmed
                        onChosen: {
                            PowerProfiles.profile = modelData.profile;
                            menu.choosingMode = false;
                        }
                    }
                }
            }
        }

        RowLayout {   // brightness
            Layout.topMargin: Theme.sectionGap - 2
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.menuRowHeight
            spacing: 10
            transform: Translate { y: limitList.offset + modeList.offset }

            Icon {
                path: Icons.brightness
                color: Theme.text
                Layout.preferredWidth: width
                Layout.preferredHeight: height
            }
            Slider {
                id: slider
                property bool dragging: false
                Layout.fillWidth: true
                value: menu.brightness
                onMoved: value => { dragging = true; menu.setBrightness(value); }
                onSettled: dragging = false
            }
            Label {
                text: Math.round(menu.brightness * 100)
                color: Theme.dimmed
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 26
                Layout.rightMargin: 2
            }
        }
    }
}
