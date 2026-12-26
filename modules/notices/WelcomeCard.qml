import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The first time sula is used: where things are. Each line opens what it says, with the keys it has here, if any.
StandingCard {
    id: card
    required property var screen
    icon: Icons.sula
    title: "Welcome to Sula"
    note: "Get started with the basics"
    onClosed: FirstUse.close()
    Component.onCompleted: Actions.look()

    property bool themed: false   // some of the apps here can take sula's colours
    Process {
        running: true
        command: ["python3", Quickshell.shellPath("system/apps/sync"), "--list"]
        stdout: StdioCollector { onStreamFinished: card.themed = text.trim() !== "" }
    }

    readonly property var lines: [
        { name: "Search", icon: Icons.search, keys: Shortcuts.keysOf("launcher"), run: () => Launch.toggle(card.screen.name) },
        ...["clipboard", "screenshot", "edit", "settings"].map(id => Actions.usable.find(action => action.id === id)).filter(action => action).map(action => ({
            name: ({ clipboard: "Clipboard history", settings: "Settings" })[action.id] ?? action.name, icon: action.icon, keys: Actions.keysOf(action), run: action.run })),
        ...(Shortcuts.readable ? [{ name: "Keyboard shortcuts", icon: Icons.keyboard, keys: "",
            run: () => Settings.show({ page: "input", card: "Keyboard shortcuts", id: "Keyboard shortcuts", genericName: "Keyboard" }) }] : []),
        ...(card.themed ? [{ name: "Theme other apps", icon: Icons.palette, keys: "",
            run: () => Settings.show({ page: "appearance", card: "App appearance", id: "App appearance", genericName: "Material" }) }] : [])
    ]

    Rectangle { width: parent.width; height: 1; color: Theme.outline }
    Item { width: 1; height: 6 }
    Repeater {
        model: card.lines
        MenuRow {
            required property var modelData
            width: card.width - 32
            text: modelData.name
            icon: modelData.icon
            status: modelData.keys
            clickable: card.shown
            onChosen: modelData.run()
        }
    }
}
