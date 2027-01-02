import QtQuick
import Quickshell
import qs.common
import qs.common.state
import qs.services

// What this is. An update shows here only when there is one: a button to install it.
Column {
    id: page
    required property var view
    readonly property bool settled: About.ready   // until then it waits, unseen
    Component.onCompleted: Updates.look()

    SettingAppear {
        shown: Updates.found || Updates.installing
        ready: Updates.checkedAt !== null || Updates.error !== ""
        Item {
            width: parent.width
            height: update.height + Theme.settingsGap
            PillButton {
                id: update
                text: Updates.installing ? "Updating…" : "Update"
                icon: Icons.update
                waiting: Updates.installing
                onChosen: { Cove.tap(); Updates.install(); }
                SettingFound { view: page.view; name: "Software update" }
            }
        }
        Label {
            visible: Updates.installError !== ""
            width: parent.width
            bottomPadding: Theme.settingsGap
            text: Updates.installError === "requirements" ? "This update needs " + Updates.missing.join(" and ") + ". Install or update "
                    + (Updates.missing.length > 1 ? "them" : "it") + ", then try again."
                : "Could not install the update. Check for changes to local Sula files and try again."
            horizontalAlignment: Text.AlignHCenter
            color: Theme.dimmed
            wrapMode: Text.Wrap
        }
    }
    // What of sula lives in the system, and is still of the version before
    SettingAppear {
        shown: Updates.unfinished
        ready: Updates.checkedAt !== null || Updates.error !== ""
        Item {
            width: parent.width
            height: rest.height + Theme.settingsGap
            PillButton {
                id: rest
                text: Updates.finishing ? "Updating…" : "Finish update"
                icon: Icons.update
                waiting: Updates.finishing
                onChosen: { Cove.tap(); Updates.finishLeft(); }
            }
        }
        Label {
            width: parent.width
            bottomPadding: Theme.settingsGap
            text: "The " + Updates.left.map(part => part === "login" ? "login screen" : "battery charge limit").join(" and the ")
                + (Updates.left.length > 1 ? " were" : " was") + " not updated."
            horizontalAlignment: Text.AlignHCenter
            color: Theme.dimmed
            wrapMode: Text.Wrap
        }
    }
    SettingSection {
        title: "System"
        icon: Icons.cpu
        CardAbout { width: parent.width; view: page.view }
    }
    Item { width: 1; height: Theme.settingsGap; visible: Updates.packaged === "" }
    SettingSection {
        visible: Updates.packaged === ""
        title: "Updates"
        icon: Icons.update
        SettingRows {
            SettingChoice {
                view: page.view
                text: "New versions"
                note: Updates.automatic ? "Installed while you are away." : ""
                searchable: false
                options: [{ value: "off", name: "Do nothing" }, { value: "notify", name: "Notify me" }, { value: "install", name: "Install automatically" }]
                current: Updates.mode
                value: options.find(one => one.value === current).name
                onDecided: value => Updates.setMode(value)
            }
        }
    }
    Item { width: 1; height: Theme.settingsGap }
    SettingSection {
        title: "Feedback"
        icon: Icons.edit
        SettingRows {
            SettingToggle {
                visible: Telemetry.available
                view: page.view
                text: "Send usage statistics"
                note: "Once a week. No ID or IP address is stored."
                on: Telemetry.on
                onToggled: value => Telemetry.set(value)
            }
            SettingLine {   // a filled-in form, which shows all that is in it
                view: page.view
                text: "Report a problem"
                value: "GitHub"
                onChosen: Launch.run(["python3", Quickshell.shellPath("scripts/sula"), "report", "--open"], "")
            }
        }
    }
    Item { width: 1; height: Theme.settingsGap }
    SettingSection {
        title: "Credits"
        icon: Icons.file
        SettingRows {
            SettingLine {   // their licence asks for the link
                view: page.view
                text: "Weather data"
                value: "Open-Meteo"
                onChosen: Launch.run(["xdg-open", "https://open-meteo.com/"], "")
            }
        }
    }
}
