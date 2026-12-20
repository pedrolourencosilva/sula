import QtQuick
import Quickshell
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Timer { id: cleared; interval: Theme.settingsFound }
    Connections {
        target: Clipboard
        function onClearFinished(success) { if (success) cleared.restart(); }
    }
    readonly property var kinds: [
        { name: "Browser", icon: Icons.globe, types: ["browser"] },
        { name: "Files", icon: Icons.folder, types: ["inode/directory"] },
        { name: "Images", icon: Icons.image, types: ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp"] },
        { name: "Video", icon: Icons.play, types: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime"] },
        { name: "Text", icon: Icons.file, types: ["text/plain"] }
    ]
    // Asked as the page opens (it takes some 600 ms), so that the names are there when the card comes out.
    Component.onCompleted: DefaultApps.refresh([].concat(...kinds.map(k => k.types)))

    SettingSection {
        title: "Apps"
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Default apps"
                icon: Icons.apps
                content: CardDefaultApps { view: page.view; kinds: page.kinds }
            }
            SettingGroup {
                view: page.view
                text: "Start with the session"
                icon: Icons.play
                content: CardStartup { view: page.view }
            }
        }
    }
    SettingSection {
        title: "Language and region"
        note: LocaleOptions.error === "" ? "Language and region apply at the next login." : "The language could not be saved."
        LanguageRows { view: page.view }
    }
    SettingSection {
        title: "Desktop tools"
        SettingRows {
            SettingGroup {
                view: page.view
                text: "Calendars"
                icon: Icons.calculate
                content: CardCalendars { view: page.view }
            }
            SettingLine {
                view: page.view
                text: "Screenshots folder"
                icon: Icons.folder
                value: Screenshot.folder ? Screenshot.folder.replace(Quickshell.env("HOME"), "~") : "Default"
                chevron: true
                usable: !FolderChooser.busy
                onChosen: {
                    Cove.tap();
                    FolderChooser.choose("Where screenshots are saved", Screenshot.folder, path => Screenshot.setFolder(path));
                }
            }
            SettingToggle {
                view: page.view
                text: "Keep clipboard history"
                note: "What you copy stays until you clear it"
                icon: Icons.file
                on: Options.clipboardRecording
                onToggled: value => Clipboard.setRecording(value)
            }
            SettingGroup {
                view: page.view
                text: "Clear the clipboard"
                value: cleared.running ? "Cleared" : Clipboard.clearError !== "" ? "That did not work" : ""
                icon: Icons.clear
                content: SettingCard {
                    CardNote { text: "Everything that was copied goes away for good. Pinned items are kept."; topPadding: 8 }
                    SettingLine {
                        view: page.view
                        inset: 10
                        text: "Clear it now"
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
