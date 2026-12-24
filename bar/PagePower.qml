import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property var profileNames: ({ "power-saver": "Power saver", balanced: "Balanced", performance: "Performance" })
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
                onPicked: name => PowerOptions.set(PowerOptions.profiles.find(id => page.profileNames[id] === name))
            }
        }
    }
    // A choice never changes another timer. Keep custom values readable.
    component Idle: SettingChoice {
        required property string field
        required property var seconds
        property int after: 0
        property int before: 0
        view: page.view
        usable: !IdleOptions.busy
        function label(t) {
            if (!t) return "Never";
            if (t % 3600 === 0) return (t / 3600) + " h";
            if (t % 60 === 0) return (t / 60) + " min";
            return Math.floor(t / 60) + " min " + (t % 60) + " s";
        }
        current: IdleOptions[field]
        value: label(current)
        options: seconds.filter(t => !t || (t > after && (!before || t < before)))
            .map(t => ({ value: t, name: label(t) }))
        onPicked: t => {
            const times = { lock: IdleOptions.lock, screenOff: IdleOptions.screenOff, sleep: IdleOptions.sleep };
            times[field] = t;
            IdleOptions.update(IdleOptions.dim, times.lock, times.screenOff, times.sleep);
        }
    }
    CardNote {
        visible: !page.view.support.power
        text: PowerOptions.ready ? "Power settings are unavailable on this system." : "Checking available power settings…"
    }
    SettingSection {
        title: "When inactive"
        visible: page.view.support.idle
        note: "Changes take effect the next time you log in."
        SettingRows {
            Idle {
                text: "Lock screen after"; icon: Icons.lock; field: "lock"
                seconds: [60, 300, 600, 0]
                after: IdleOptions.dim
                before: IdleOptions.screenOff || IdleOptions.sleep
            }
            Idle {
                text: "Turn off display after"; icon: Icons.computer; field: "screenOff"
                seconds: [300, 450, 600, 1800, 0]
                after: IdleOptions.lock || IdleOptions.dim
                before: IdleOptions.sleep
            }
            Idle {
                text: "Sleep after"; icon: Icons.sleep; field: "sleep"
                seconds: [600, 900, 1800, 3600, 0]
                after: IdleOptions.screenOff || IdleOptions.lock || IdleOptions.dim
            }
        }
    }
    SettingSection {
        title: "Battery"
        visible: ChargeLimit.percent > 0
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Charge limit"
                note: "Stop charging at this level to extend the life of the battery."
                icon: Icons.batteryLimit
                options: ["60 %", "80 %", "100 %"]
                usable: ChargeLimit.percent > 0
                value: ChargeLimit.percent > 0 ? ChargeLimit.percent + " %" : ""
                onPicked: name => ChargeLimit.set(parseInt(name))
            }
        }
    }
}
