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

    function unfold(name) { view.opened = view.opened === name ? "" : name; }
    component Card: SettingUnfold {   // under a row of blocks
        property string name
        view: page.view
        out: page.view.opened === name
        width: parent?.width ?? 0
        lead: Theme.settingsTileGap
    }
    component Block: SettingTile {
        view: page.view
        open: page.view.opened === text
        onChosen: page.unfold(text)
    }

    SettingSection {
        title: "Apps"
        Column {
            width: parent.width
            SettingTiles {
                Block { across: 4; text: "Default apps"; note: "Browser, files, terminal"; icon: Icons.apps }
                Block { across: 4; text: "Start with the session"; note: "Apps opened at login"; icon: Icons.play }
                Block { across: 4; text: "Language and region"; note: "Words, dates, numbers"; icon: Icons.globe }
                Block { across: 4; text: "About"; note: "Kyma"; icon: Icons.computer }
            }
            Card { name: "Default apps"; content: CardDefaultApps { view: page.view; kinds: page.kinds } }
            Card { name: "Start with the session"; content: CardStartup { view: page.view } }
            Card { name: "Language and region"; content: CardLanguage { view: page.view } }
            Card { name: "About"; content: CardAbout { view: page.view } }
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
        SettingRows {
            SettingLine {
                view: page.view
                text: "Update Kyma"
                icon: Icons.bolt
                note: Updates.installing ? "Updating, the shell restarts in a moment"
                    : Updates.installError !== "" ? "Could not update. Your own changes are in the way."
                    : !Updates.enabled ? "Turn on update notices to look for it"
                    : Updates.busy ? "Looking…"
                    : Updates.state === "available" ? Updates.count + (Updates.count === 1 ? " new change" : " new changes") + " on GitHub"
                    : Updates.state === "current" ? "Kyma is up to date"
                    : "Could not look for it"
                value: Updates.state === "available" ? "Update" : Updates.enabled && !Updates.busy ? "Check now" : ""
                usable: Updates.enabled && !Updates.busy && !Updates.installing
                onChosen: { if (Updates.state === "available") Updates.install(); else Updates.refresh(); }
            }
            SettingToggle {
                view: page.view
                text: "Update notices"
                note: "Looks every hour and says when there is a new Kyma"
                icon: Icons.bolt
                on: Updates.enabled
                onToggled: value => Updates.setEnabled(value)
            }
        }
    }
    SettingSection {
        title: "Data"
        Column {
            width: parent.width
            SettingTiles {
                Block { across: 3; text: "Calendars"; note: "Your events"; icon: Icons.calculate }
                SettingTile {
                    view: page.view
                    across: 3
                    text: "Screenshots folder"
                    note: Screenshot.folder !== "" ? Screenshot.folder.replace(Quickshell.env("HOME"), "~") : "Where captures go"
                    icon: Icons.folder
                    usable: !FolderChooser.busy
                    onChosen: FolderChooser.choose("Where screenshots are saved", Screenshot.folder, path => Screenshot.setFolder(path))
                }
                Block {
                    id: clear
                    across: 3
                    text: "Clear the clipboard"
                    note: cleared.running ? "Cleared" : Clipboard.clearError !== "" ? "That did not work" : "All that was copied"
                    icon: Icons.clear
                }
            }
            Card { name: "Calendars"; content: CardCalendars { view: page.view } }
            Card {
                name: "Clear the clipboard"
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
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Keep clipboard history"
                note: "What you copy stays until you clear it"
                icon: Icons.file
                on: Options.clipboardRecording
                onToggled: value => Clipboard.setRecording(value)
            }
        }
    }
}
