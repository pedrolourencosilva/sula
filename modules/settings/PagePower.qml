import QtQuick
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

    SettingSection {
        title: "Power"
        visible: PowerOptions.profiles.length > 1
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Power mode"
                icon: Icons.speed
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
        visible: !page.view.support.power
        text: PowerOptions.ready ? "Power settings are unavailable on this system." : "Checking available power settings…"
    }
    SettingSection {
        title: "When inactive"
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
            Idle { text: "Lock screen after"; icon: Icons.lock; kind: "lock" }
            Idle { text: "Turn off display after"; icon: Icons.computer; kind: "screenOff" }
            Idle { text: "Sleep after"; icon: Icons.sleep; kind: "sleep" }
        }
    }
    SettingSection {
        title: "Battery"
        visible: ChargeLimit.percent > 0
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Charge limit"
                icon: Icons.batteryLimit
                options: ["60%", "80%", "100%"]
                usable: ChargeLimit.percent > 0
                value: ChargeLimit.percent > 0 ? ChargeLimit.percent + "%" : ""
                onDecided: name => ChargeLimit.set(parseInt(name))
            }
        }
    }
}
