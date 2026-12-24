import QtQuick
import Quickshell
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Component.onDestruction: Agenda.forget()   // what was taken out can no longer come back
    Timer { id: cleared; interval: Theme.settingsFound }
    Connections {
        target: Clipboard
        function onClearFinished(success) { if (success) cleared.restart(); }
    }

    SettingSection {
        title: "Startup"
        visible: page.view.support.startup
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Startup apps"
                note: "Apps that open when you log in."
                icon: Icons.launch
                content: CardStartup { view: page.view }
            }
        }
    }
    SettingSection {
        title: "Calendar"
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Calendars"
                icon: Icons.calendar
                content: CardCalendars { view: page.view }
            }
            SettingChoice {
                view: page.view
                text: "Week starts on"
                icon: Icons.week
                options: ["System default", "Monday", "Sunday"]
                value: current
                current: Options.calendarFirstWeekday === 1 ? "Monday"
                    : Options.calendarFirstWeekday === 0 ? "Sunday" : "System default"
                onDecided: day => day === "System default" ? Options.unset("calendarFirstWeekday")
                    : Options.set("calendarFirstWeekday", day === "Monday" ? 1 : 0)
            }
        }
    }
    SettingSection {
        title: "Screenshots"
        visible: page.view.support.screenshots
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Save screenshots"
                note: "When off, screenshots are only copied to the clipboard."
                icon: Icons.save
                on: Options.screenshotSave
                onToggled: value => Options.set("screenshotSave", value)
            }
            SettingLine {
                visible: Options.screenshotSave
                view: page.view
                text: "Screenshots folder"
                icon: Icons.folder
                value: Screenshot.folder ? Screenshot.folder.replace(Quickshell.env("HOME"), "~") : "Default"
                chevron: true
                usable: !FolderChooser.busy
                onChosen: {
                    Cove.tap();
                    FolderChooser.choose("Choose a folder for screenshots", Screenshot.folder, path => Screenshot.setFolder(path));
                }
            }
        }
    }
    SettingSection {
        title: "Clipboard"
        visible: page.view.support.history
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Clipboard history"
                note: "Keep what you copy so you can paste it again later."
                icon: Icons.file
                on: Options.clipboardRecording
                onToggled: value => Clipboard.setRecording(value)
            }
            SettingGroup {
                view: page.view
                text: "Clear clipboard history"
                value: cleared.running ? "Cleared" : Clipboard.clearError !== "" ? "Could not clear history" : ""
                icon: Icons.clear
                content: Column {
                    CardNote { text: "Pinned items are kept."; topPadding: 8 }
                    SettingLine {
                        view: page.view
                        text: "Clear history"
                        icon: Icons.clear
                        onChosen: { Cove.tap(); Clipboard.clear(); page.view.opened = ""; }
                    }
                }
            }
        }
    }
    SettingSection {
        title: "Open settings as"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [{ value: "menu", name: "Menu", art: menu }, { value: "window", name: "Window", art: window_ }]
            value: Options.settings === "window" ? "window" : "menu"
            onChosen: value => Options.set("settings", value)
            Component { id: menu; ScreenSketch { shows: "menu" } }
            Component { id: window_; ScreenSketch { shows: "window" } }
            SettingFound { view: page.view; name: "Open settings as" }
        }
    }
}
