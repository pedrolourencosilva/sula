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
                note: Updates.error === "local" ? "This copy of Sula cannot update itself. Update it the way you installed it."
                    : Updates.installError !== "" ? "Could not install the update. The files of Sula may have been changed on this computer."
                    : Updates.state === "stale" || Updates.state === "unavailable" ? "Could not check for updates. Check your connection and try again."
                    : Updates.state === "available" && Updates.version !== "" ? "Sula " + Updates.version + " is available" : ""
                value: {
                    if (Updates.installing) return "Updating…";
                    switch (Updates.state) {
                    case "available": return "Update";
                    case "current": return "Up to date";
                    case "checking": return "Checking…";
                    case "disabled": return "Check for updates";
                    case "unavailable": return Updates.error === "local" ? "" : "Try again";
                    case "stale": return Updates.count > 0 ? "Update found earlier" : "Up to date at the last check";
                    default: return "Check for updates";
                    }
                }
                clickable: !Updates.busy && !Updates.installing
                onChosen: {
                    Cove.tap();
                    if (Updates.state === "available") Updates.install();
                    else Updates.refresh(true);
                }
            }
        }
    }
    SettingSection {
        title: "System"
        CardAbout { width: parent.width; view: page.view }
    }
}
