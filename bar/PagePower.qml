import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property var profileNames: ({ "power-saver": "Saver", balanced: "Balanced", performance: "Fast" })
    property var release: null   // the profiles are followed while the page is up
    Component.onCompleted: release = PowerOptions.acquire()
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
    SettingSection {
        title: "When idle"
        SettingRows {
            SettingPick { view: page.view; text: "Lock after"; icon: Icons.lock; options: ["1 min", "5 min", "10 min", "Never"]; usable: false }
            SettingPick { view: page.view; text: "Screen off after"; icon: Icons.computer; options: ["5 min", "10 min", "30 min", "Never"]; usable: false }
            SettingPick { view: page.view; text: "Sleep after"; icon: Icons.sleep; options: ["15 min", "30 min", "1 h", "Never"]; usable: false }
        }
    }
    SettingSection {
        title: "Battery"
        SettingRows {
            SettingPick { view: page.view; text: "Closing the lid"; icon: Icons.power; options: ["Sleeps", "Locks", "Nothing"]; usable: false }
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
