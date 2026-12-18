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

    // The update: a block at the top, lit (white, as "Edit bar") when there is something to install.
    Item {
        id: update
        readonly property bool ready: Updates.state === "available"
        readonly property bool usable: ready ? !Updates.installing : Updates.enabled && !Updates.busy
        width: parent.width
        height: Theme.settingsBlock
        Rectangle {
            anchors.fill: parent
            radius: Theme.menuRadius
            color: update.ready ? Theme.text : Theme.settingsTileColor
            opacity: update.usable ? 1 : Theme.disabled.a
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: update.ready ? Theme.dark : Theme.highlight
                opacity: (update.ready ? 0.08 : 1) * glow.value
                Spring { id: glow; target: tap.containsMouse && update.usable ? 1 : 0 }
            }
            Item {
                anchors.fill: parent
                scale: press.factor
                Icon { x: Theme.settingsInset; y: 14; path: Icons.bolt; color: update.ready ? Theme.dark : Theme.text }
                Column {
                    x: Theme.settingsInset
                    width: parent.width - x - 12
                    anchors { bottom: parent.bottom; bottomMargin: 12 }
                    spacing: 2
                    Label {
                        width: parent.width
                        font.weight: Theme.strongWeight
                        elide: Text.ElideRight
                        color: update.ready ? Theme.dark : Theme.text
                        text: update.ready ? "Update Kyma" : Updates.state === "current" ? "Kyma is up to date" : "Update Kyma"
                    }
                    Label {
                        width: parent.width
                        elide: Text.ElideRight
                        color: update.ready ? Theme.dark : Theme.dimmed
                        text: Updates.installing ? "Updating, the shell restarts in a moment"
                            : Updates.installError !== "" ? "Could not update. Your own changes are in the way."
                            : Updates.busy ? "Looking…"
                            : update.ready ? "A new Kyma is out, " + Updates.count + (Updates.count === 1 ? " new change" : " new changes")
                            : !Updates.enabled ? "Turned off in Notifications"
                            : Updates.state === "current" ? "Tap to check again"
                            : "Could not look for it"
                    }
                }
            }
            PressSpring { id: press; held: tap.pressed; contentSize: update.width }
            MouseArea {
                id: tap
                anchors.fill: parent
                hoverEnabled: true
                enabled: update.usable
                onClicked: { Cove.tap(); if (update.ready) Updates.install(); else Updates.refresh(); }
            }
        }
        SettingFound { view: page.view; name: "Update Kyma" }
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
