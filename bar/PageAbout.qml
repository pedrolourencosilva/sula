import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Sula"
        SettingRows {
            SettingLine {
                view: page.view
                text: "Software update"
                icon: Icons.bolt
                note: Updates.installError !== "" ? "Could not apply the update. Check your local changes."
                    : Updates.state === "stale" ? "The latest check failed. Showing the previous result."
                    : Updates.state === "available" && Updates.version !== "" ? "Sula " + Updates.version + " is available" : ""
                value: {
                    if (Updates.installing) return "Updating…";
                    switch (Updates.state) {
                    case "available": return "Update";
                    case "current": return "Up to date";
                    case "checking": return "Checking…";
                    case "disabled": return "Update notices off";
                    case "unavailable": return "Could not check";
                    case "stale": return Updates.count > 0 ? "Update previously found" : "Previously up to date";
                    default: return "Check for updates";
                    }
                }
                clickable: Updates.enabled && !Updates.busy && !Updates.installing
                onChosen: {
                    Cove.tap();
                    if (Updates.state === "available") Updates.install();
                    else Updates.refresh();
                }
            }
        }
    }
    SettingSection {
        title: "System"
        CardAbout { width: parent.width; view: page.view }
    }
}
