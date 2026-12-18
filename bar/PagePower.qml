import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property var profileNames: ({ "power-saver": "Saver", balanced: "Balanced", performance: "Fast" })
    property var release: null   // the profiles are followed while the page is up
    Component.onCompleted: {
        release = PowerOptions.acquire();
        LidOptions.refresh();   // one probe, to know whether there is a lid at all
    }
    Component.onDestruction: if (release) release()

    SettingSection {
        title: "Power"
        visible: !PowerOptions.ready || PowerOptions.available   // no profiles to offer, no section
        SettingRows {
            SettingPick {
                view: page.view
                text: "Power profile"
                icon: Icons.speed
                options: PowerOptions.profiles.map(id => page.profileNames[id])
                usable: PowerOptions.available
                value: page.profileNames[PowerOptions.profile] ?? ""
                onPicked: name => PowerOptions.set(PowerOptions.profiles.find(id => page.profileNames[id] === name))
            }
        }
    }
    // Dimming goes at half the time to the lock, as in the first hypridle file. A time that would
    // come before another is not taken: the lines keep what they had.
    function setIdle(field, seconds) {
        const times = { lock: IdleOptions.lock, screenOff: IdleOptions.screenOff, sleep: IdleOptions.sleep };
        times[field] = seconds;
        IdleOptions.set(times.lock ? Math.round(times.lock / 2) : 0, times.lock, times.screenOff, times.sleep);
    }
    component Idle: SettingPick {
        property string field
        property var seconds: []
        view: page.view
        usable: IdleOptions.ready && IdleOptions.error === ""
        value: options[seconds.indexOf(IdleOptions[field])] ?? ""
        onPicked: name => page.setIdle(field, seconds[options.indexOf(name)])
    }
    SettingSection {
        title: "When idle"
        SettingRows {
            Idle { text: "Lock after"; icon: Icons.lock; field: "lock"; options: ["1 min", "5 min", "10 min", "Never"]; seconds: [60, 300, 600, 0] }
            Idle { text: "Screen off after"; icon: Icons.computer; field: "screenOff"; options: ["5 min", "10 min", "30 min", "Never"]; seconds: [300, 600, 1800, 0] }
            Idle { text: "Sleep after"; icon: Icons.sleep; field: "sleep"; options: ["15 min", "30 min", "1 h", "Never"]; seconds: [900, 1800, 3600, 0] }
        }
    }
    SettingSection {
        title: "Battery"
        SettingRows {
            SettingPick {
                readonly property var ids: ["sleep", "lock", "nothing"]
                view: page.view
                visible: !LidOptions.ready || LidOptions.available   // no lid, no line
                text: "Closing the lid"
                icon: Icons.power
                options: ["Sleeps", "Locks", "Nothing"]
                usable: LidOptions.ready && LidOptions.error === ""
                value: LidOptions.battery === LidOptions.ac ? options[ids.indexOf(LidOptions.battery)] ?? "" : ""
                onPicked: name => { const id = ids[options.indexOf(name)]; LidOptions.set(id, id); }
            }
            SettingPick {
                view: page.view
                text: "Charge up to"
                icon: Icons.batteryLimit
                options: ["60 %", "80 %", "100 %"]
                usable: ChargeLimit.percent > 0
                value: ChargeLimit.percent > 0 ? ChargeLimit.percent + " %" : ""
                onPicked: name => ChargeLimit.set(parseInt(name))
            }
        }
    }
}
