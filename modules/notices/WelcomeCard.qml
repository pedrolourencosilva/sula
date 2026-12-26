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

// The first time sula is used: where things are, as a notification that stays until it is closed. Each line opens what it says, with
// the keys it has here, if any. It goes up while a menu needs its place, over a full screen window and while the desktop is edited.
Item {
    id: card
    required property var screen
    property bool shown: true
    property bool low: false   // the glass comes from the bottom of the screen
    readonly property real seen: Math.max(0, Math.min(1, presence.value))
    height: Math.max(0, presence.grown() * full)
    clip: true

    readonly property real full: content.implicitHeight + Theme.noticeGap
    property bool arrived: false
    Component.onCompleted: { Actions.look(); Qt.callLater(() => card.arrived = true); }
    signal gone()
    Spring { id: presence; target: card.arrived && card.shown ? 1 : 0; onRunningChanged: if (!running && target === 0 && card.arrived) Qt.callLater(card.gone) }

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
        ...(card.themed ? [{ name: "Match other apps to Sula", icon: Icons.palette, keys: "",
            run: () => Settings.show({ page: "appearance", card: "App appearance", id: "App appearance", genericName: "Material" }) }] : [])
    ]

    Column {
        id: content
        x: 16
        y: (card.low ? 0 : card.height - card.full) + Theme.noticeGap / 2   // comes down with the glass
        width: parent.width - 32
        opacity: Math.max(0, Math.min(1, presence.value * 1.6 - 0.6))

        Item {
            width: parent.width
            height: words.height + 8
            Icon { path: Icons.sula }
            Column {
                id: words
                x: Theme.menuIndent
                width: parent.width - x - cross.width - 15
                spacing: 2
                Label { text: "Welcome to Sula"; font.weight: Theme.strongWeight }
                Label { width: parent.width; text: "Here is where things are."; color: Theme.dimmed; wrapMode: Text.Wrap }
            }
            CloseButton { id: cross; anchors { right: parent.right; rightMargin: 5 }   // as on what arrives above it
                shown: card.shown; onClicked: { Cove.tap(); FirstUse.close(); } }
        }
        Rectangle { width: parent.width; height: 1; color: Theme.outline }
        Item { width: 1; height: 6 }
        Repeater {
            model: card.lines
            MenuRow {
                required property var modelData
                width: content.width
                text: modelData.name
                icon: modelData.icon
                status: modelData.keys
                clickable: card.shown
                onChosen: modelData.run()
            }
        }
    }
}
