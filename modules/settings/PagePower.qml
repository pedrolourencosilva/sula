import QtQuick
import Quickshell.Services.UPower
import qs.common
import qs.common.options
import qs.services

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property var profileNames: ({ "power-saver": "Power saver", balanced: "Balanced", performance: "Performance" })
    readonly property bool settled: PowerOptions.ready && view.support.idleKnown   // until then it waits, unseen
    property var release: null   // the profiles are followed while the page is up
    Component.onCompleted: {
        release = PowerOptions.acquire();
        IdleOptions.refresh();
    }
    Component.onDestruction: if (release) release()

    Column {   // the battery now, with the charge limit marked
        id: level
        readonly property var battery: UPower.displayDevice
        readonly property real part: battery?.percentage ?? 0
        visible: battery?.isPresent ?? false
        width: parent.width
        spacing: Theme.settingsLinePad
        Row {
            spacing: Theme.settingsLinePad
            Label {
                id: figure
                text: Math.round(level.part * 100) + "%"
                font.pixelSize: Theme.widgetDigits
                font.weight: Theme.strongWeight
                leftPadding: -drawn.tightBoundingRect.x   // so large, the space a figure has at its left shows: it starts where the bar under it does
                TextMetrics { id: drawn; text: figure.text; font: figure.font }
            }
            Label {
                anchors.baseline: figure.baseline
                color: Theme.dimmed
                text: BatteryTime.text || (BatteryTime.charging ? "Charging" : BatteryTime.draining ? "" : "Not charging")
            }
        }
        Rectangle {
            width: parent.width; height: 8; radius: 4
            color: Theme.settingsTileColor
            Rectangle { width: parent.width * filled.value; height: 8; radius: 4; color: Theme.text; Spring { id: filled; target: level.part } }
            Rectangle {
                visible: ChargeLimit.percent > 0 && ChargeLimit.percent < 100
                x: parent.width * mark.value; y: -4; width: 2; height: 16; radius: 1
                color: Theme.dimmed
                Spring { id: mark; target: ChargeLimit.percent / 100 }
            }
        }
    }
    SettingSection {
        title: "Battery"
        icon: Icons.battery
        visible: ChargeLimit.percent > 0
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Charge limit"
                options: ["60%", "80%", "100%"]
                usable: ChargeLimit.percent > 0
                value: ChargeLimit.percent > 0 ? ChargeLimit.percent + "%" : ""
                onDecided: name => ChargeLimit.set(parseInt(name))
            }
        }
    }
    SettingSection {
        title: "Power"
        icon: Icons.speed
        visible: PowerOptions.profiles.length > 1
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Power mode"
                options: PowerOptions.profiles.map(id => page.profileNames[id])
                usable: PowerOptions.available
                value: page.profileNames[PowerOptions.profile] ?? ""
                onDecided: name => PowerOptions.set(PowerOptions.profiles.find(id => page.profileNames[id] === name))
            }
        }
    }
    // A choice never changes another timer. Keep custom values readable.
    component Idle: SettingChoice {
        required property string kind
        view: page.view
        searchable: false
        function label(t) {
            if (!t) return "Never";
            return [[Math.floor(t / 3600), "h"], [Math.floor(t % 3600 / 60), "min"], [t % 60, "s"]]
                .filter(part => part[0]).map(part => part.join(" ")).join(" ");
        }
        current: IdleOptions[kind]
        value: label(current)
        // One of the person's own file may not be in the list
        options: [...new Set(IdleOptions.choices[kind].concat(current))].sort((a, b) => (a || Infinity) - (b || Infinity))
            .map(t => ({ value: t, name: label(t) }))
        onDecided: t => IdleOptions.set(kind, t)
    }
    CardNote {
        x: 0
        visible: !page.view.support.power
        text: PowerOptions.ready ? "Power settings are unavailable on this system." : "Checking available power settings…"
    }
    SettingSection {
        title: "When inactive"
        icon: Icons.sleep
        visible: page.view.support.hypridle && IdleOptions.ready
        note: IdleOptions.waiting ? "The new times apply once apps stop keeping the screen awake."
            : IdleOptions.refused ? "Could not save these times. Try again."
            : IdleOptions.available ? ""
            : IdleOptions.error === "stopped" ? "Start the idle service to change these times."
            : IdleOptions.error === "missing" ? "Set up the idle service before changing these times."
            : IdleOptions.error === "custom" || IdleOptions.error === "conflict" ? "These times are managed outside Sula. Change them in your idle settings."
            : "Could not load these times. Reopen settings to try again."
        SettingRows {
            visible: IdleOptions.available
            Idle { text: "Lock screen after"; kind: "lock" }
            Idle { text: "Turn off display after"; kind: "screenOff" }
            Idle { text: "Sleep after"; kind: "sleep" }
        }
    }
}
