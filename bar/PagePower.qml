import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Power"
        SettingRows {
            SettingPick { view: page.view; text: "Power profile"; icon: Icons.speed; options: ["Saver", "Balanced", "Fast"]; usable: false }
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
