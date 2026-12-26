import QtQuick
import Quickshell
import qs.common
import qs.common.options
import qs.services
import qs.common.state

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
        icon: Icons.launch
        visible: page.view.support.startup
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Startup apps"
                content: CardStartup { view: page.view }
            }
        }
    }
    SettingSection {
        title: "Calendar"
        icon: Icons.calendar
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Calendars"
                content: CardCalendars { view: page.view }
            }
            SettingChoice {
                view: page.view
                text: "Week starts on"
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
        icon: Icons.captureRegion
        visible: page.view.support.screenshots
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Save screenshots"
                note: "Screenshots are always copied to the clipboard."
                on: Options.screenshotSave
                onToggled: value => Options.set("screenshotSave", value)
            }
            SettingAppear {
                shown: Options.screenshotSave
                SettingLine {
                    view: page.view
                    text: "Screenshots folder"
                    value: Screenshot.folder ? Screenshot.folder.replace(Quickshell.env("HOME"), "~") : "Default"
                    leaves: true
                    usable: !FolderChooser.busy
                    onChosen: {
                        Cove.tap();
                        FolderChooser.choose("Choose a folder for screenshots", Screenshot.folder, path => Screenshot.setFolder(path));
                    }
                }
            }
        }
    }
    SettingSection {
        title: "Clipboard"
        icon: Icons.clipboard
        visible: page.view.support.history
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Clipboard history"
                on: Options.clipboardRecording
                onToggled: value => Clipboard.setRecording(value)
            }
            SettingLine {
                view: page.view
                text: "Open clipboard history"
                value: Shortcuts.keysOf("clipboard")
                onChosen: { Cove.tap(); Clipboard.toggle(); }
            }
            SettingLine {
                view: page.view
                text: "Clear clipboard history"
                asks: "Clear all but pinned"
                value: cleared.running ? "Cleared" : Clipboard.clearError !== "" ? "Could not clear history" : ""
                onConfirmed: Clipboard.clear()
            }
        }
    }
    SettingSection {
        title: "Open settings as"
        icon: Icons.window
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
