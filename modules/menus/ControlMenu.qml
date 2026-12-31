import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// Wi-Fi and Bluetooth, what stays on, brightness and volume, locking and power. The list of the networks or of the devices takes
// the place of all of it.
Item {
    id: menu

    signal chosen()

    property real apart: 1   // from one piece with the bar (0) to off it (1), from MenuHost
    readonly property real joined: 1 - Math.max(0, Math.min(1, apart))

    // Off the bar the menu is cut into plates, one for each group (MenuHost, hang.frag). Joined to it, it is one glass, with
    // space between the groups and each small button on its own, all across the menu. The groups are the same in both. Opening a list, they become its plates.
    readonly property int rim: Math.round(5 * joined)   // the box of a line is then 8 from the side, as in the other menus
    readonly property int gap: 8
    readonly property real leave: Math.max(0, Math.min(1, turn.value))   // to a list
    Sections { id: sections; apart: menu.apart }   // only for `blend`: the groups here are side by side too
    readonly property var plates: {
        if (apart <= 0.5) return [];
        const w = width, y = column.y, lead = power.y + powerMode.offset;
        const list = [
            Qt.rect(0, links.y + y, w, links.height),
            Qt.rect(0, middle.y + y, modes.width, middle.height),
            Qt.rect(tools.x, middle.y + y, tools.width, middle.height),
            Qt.rect(0, levels.y + y, w, levels.height + powerMode.offset),
            Qt.rect(0, lead + y, w, power.height + below.shownHeight)
        ].filter(p => p.width > 0 && p.height > 0);
        return sections.blend(list, page.item?.plates ?? [], Math.min(1, 1.9 * leave));   // there before its text comes
    }

    // The list of the networks or of the devices, in the place of all this
    property string list: ""
    MenuSpring { id: turn; moves: true; target: menu.list !== "" ? 1 : 0 }
    readonly property var popup: page.item?.popup ?? null
    readonly property bool wantsKeyboard: page.item?.wantsKeyboard ?? false
    property bool climbs: false
    function closing() { page.item?.closing?.(); }   // a code to pair with, put away
    function reopened() { page.item?.reopened?.(); }
    onHasWifiChanged: if (!hasWifi && list === "wifi") list = ""   // unplugged: the list has no way back without it

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool hasWifi: Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    readonly property var network: Networking.devices.values.find(d => d.type === DeviceType.Wifi && d.connected)?.networks.values.find(n => n.connected) ?? null
    readonly property var paired: Bluetooth.devices.values.filter(d => d.connected)
    // An adapter may go away with airplane mode: its tile stays while the menu is open.
    property bool hasBluetooth: adapter !== null
    onAdapterChanged: if (adapter) hasBluetooth = true

    // What reads the screen starts once the menu has left it.
    property var later: null
    Component.onCompleted: Actions.look()
    Component.onDestruction: if (later) Actions.soon(later.run, later.id === "colour")

    property bool choosingPower: false
    property bool leaving: false   // asked whether to log out
    onChoosingPowerChanged: sure = ""
    onLeavingChanged: if (leaving) askedAt = Date.now()
    property bool asksToLeave: false   // which of the two is under the row, also while it closes
    function under(leave) { asksToLeave = leave; if (!below.visible) swap.snap(); }
    MenuSpring { id: swap; target: menu.asksToLeave ? 1 : 0 }

    // Logging out is only a symbol: it asks under the row, where Power unfolds, and one takes the place of the other. Restarting and shutting down ask in their own tile: a second click does it.
    // Leaving the line, or a few seconds, takes the question back. A double click is not an answer.
    property string sure: ""
    property real askedAt: 0
    onSureChanged: if (sure !== "") { askedAt = Date.now(); doubt.restart(); }
    Timer { id: doubt; interval: 4000; onTriggered: menu.sure = "" }
    function confirm(action) {
        if (sure !== action.name) sure = action.name;
        else if (Date.now() - askedAt > 400) run(...action.command);
    }

    // What this machine may do, from logind: "yes", or "challenge" when it asks for a password.
    property bool canSuspend: true
    property bool canHibernate: false

    Process {
        running: true   // the menu exists only while open, so this asks once per opening
        command: ["sh", "-c", "for m in CanSuspend CanHibernate; do busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $m; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const allowed = text.trim().split("\n").map(l => /"(yes|challenge)"/.test(l));
                if (allowed.length !== 2) return;   // logind did not answer: keep the defaults
                menu.canSuspend = allowed[0];
                menu.canHibernate = allowed[1];
            }
        }
    }

    implicitWidth: Math.round(300 * Theme.grow)
    implicitHeight: list !== "" && page.item ? page.item.implicitHeight : column.implicitHeight + 2 * rim + Math.round(6 * joined)

    function run(...command) {
        chosen();
        Quickshell.execDetached(command);
    }

    // Pipewire only sends the volume of tracked nodes.
    PwObjectTracker { objects: [menu.sink].filter(n => n) }

    Loader {
        id: page
        readonly property bool wanted: menu.list !== ""
        property string shown: ""   // stays while it goes
        onWantedChanged: if (wanted) shown = menu.list
        active: wanted || turn.value > 0.01
        width: parent.width
        visible: opacity > 0
        enabled: wanted
        opacity: Math.max(0, Math.min(1, 2 * menu.leave - 1))
        sourceComponent: shown === "bluetooth" ? devices : networks
        Component { id: networks; NetworkMenu { nested: true; width: page.width; onBack: menu.list = "" } }
        Component { id: devices; BluetoothMenu { nested: true; width: page.width; onBack: menu.list = "" } }
        Binding { target: page.item; property: "climbs"; value: menu.climbs }
        Binding { target: page.item; property: "apart"; value: menu.apart }
    }

    ColumnLayout {
        id: column
        x: menu.rim; y: menu.rim
        width: parent.width - 2 * menu.rim
        spacing: menu.gap
        opacity: Math.max(0, 1 - 2 * menu.leave)
        visible: opacity > 0
        enabled: menu.list === ""

        Item {   // the connections
            id: links
            visible: menu.hasWifi || menu.hasBluetooth
            Layout.fillWidth: true
            Layout.preferredHeight: rows.implicitHeight + 6
            Column {
                id: rows
                x: 3; y: 3
                width: parent.width - 6
                LinkRow {
                    squared: menu.joined
                    width: parent.width
                    visible: menu.hasWifi
                    text: "Wi-Fi"
                    detail: !on ? "Off" : menu.network?.name || "Not connected"
                    icon: on ? Icons.wifi : Icons.offline
                    on: Networking.wifiEnabled
                    onFlipped: Networking.wifiEnabled = !Networking.wifiEnabled
                    onOpened: menu.list = "wifi"
                }
                LinkRow {
                    squared: menu.joined
                    width: parent.width
                    visible: menu.hasBluetooth
                    enabled: menu.adapter !== null
                    text: "Bluetooth"
                    detail: !on ? "Off" : menu.paired.length > 1 ? menu.paired.length + " devices" : menu.paired[0]?.name || "No devices"
                    icon: on ? Icons.bluetooth : Icons.bluetoothOff
                    on: BluetoothLink.powered
                    onFlipped: BluetoothLink.power(!on)
                    onOpened: menu.list = "bluetooth"
                }
            }
        }

        Item {   // what stays on, and beside it what is done once
            id: middle
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            readonly property int count: modes.there.length + tools.there.length
            readonly property real cell: (width - menu.gap) / count
            readonly property int side: 16 - menu.rim   // joined: in line with the rest of the menu
            readonly property int space: 6
            readonly property real each: (width - 2 * side + space) / count - space
            readonly property real part: side + (each + space) * modes.there.length   // where the tools start
            Segments {
                id: modes
                loose: menu.joined; inset: middle.side; wide: middle.each; space: middle.space
                width: Math.round(middle.cell * there.length + (middle.part - middle.cell * there.length) * loose); height: parent.height
                Disc {
                    text: "Airplane mode"
                    icon: Icons.airplane
                    visible: menu.hasWifi || menu.hasBluetooth
                    bare: true
                    on: Airplane.on
                    onChosen: Airplane.set(!Airplane.on)
                }
                Disc {
                    text: "Do not disturb"
                    icon: Icons.bellOff
                    bare: true
                    on: Notices.quiet
                    onChosen: Notices.setQuiet(!Notices.quiet)
                }
                Disc {
                    text: "Keep awake"
                    icon: Icons.coffee
                    bare: true
                    on: Awake.on
                    onChosen: Awake.set(!Awake.on)
                }
                Disc {
                    text: "Night light"
                    icon: Icons.nightLight
                    bare: true
                    enabled: NightLight.available || !NightLight.ready   // not dimmed while it is asked
                    on: NightLight.warm
                    onChosen: NightLight.toggle()
                    Component.onCompleted: if (!NightLight.available) NightLight.refresh()
                }
            }
            Segments {
                id: tools
                loose: menu.joined; wide: middle.each; space: middle.space
                x: modes.width + Math.round(menu.gap * (1 - loose))
                width: parent.width - x; height: parent.height
                Tool { act: Actions.list.find(a => a.id === "screenshot") }
                Tool { act: Actions.list.find(a => a.id === "colour") }
            }
        }

        Item {
            id: levels
            visible: inside.implicitHeight > 0
            Layout.fillWidth: true
            Layout.preferredHeight: inside.implicitHeight + 2 * margin
            readonly property int margin: Math.round(10 - 4 * menu.joined)
            ColumnLayout {
                id: inside
                x: 16 - menu.rim; y: levels.margin
                width: parent.width - 2 * x
                spacing: 0
                PowerMode {   // a laptop has it in the battery menu
                    id: powerMode
                    visible: available && !(UPower.displayDevice?.isPresent ?? false)
                    Layout.fillWidth: true
                }
                BrightnessRow {
                    visible: DisplayBrightness.maximum > 0   // a desktop computer has none
                    transform: Translate { y: powerMode.offset }
                    Layout.preferredHeight: Theme.menuRowHeight
                }
                VolumeRow {
                    visible: menu.sink !== null && AudioDevices.present
                    transform: Translate { y: powerMode.offset }
                    Layout.preferredHeight: Theme.menuRowHeight
                    output: true
                    nodes: menu.sink ? [menu.sink] : []
                    iconOn: Icons.volumeUp
                    iconOff: Icons.volumeOff
                }
            }
        }

        Segments {
            id: power
            loose: menu.joined; inset: middle.side; space: middle.space; wide: (width - 2 * inset + space) / Math.max(1, there.length) - space
            transform: Translate { y: powerMode.offset }
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Act { text: "Lock"; icon: Icons.lock; onChosen: menu.run("loginctl", "lock-session") }   // hypridle decides what locks
            Act { text: "Sleep"; icon: Icons.sleep; visible: menu.canSuspend; onChosen: menu.run("systemctl", "suspend") }   // hypridle locks first
            Act { text: "Hibernate"; icon: Icons.hibernate; visible: menu.canHibernate; onChosen: menu.run("systemctl", "hibernate") }
            Act {
                text: "Log out"; icon: Icons.logout
                turned: menu.leaving
                onChosen: { menu.under(true); menu.leaving = !menu.leaving; menu.choosingPower = false; }
            }
            Act {
                text: "Power"; icon: Icons.power
                turned: menu.choosingPower
                onChosen: { menu.under(false); menu.choosingPower = !menu.choosingPower; menu.leaving = false; }
            }
        }
        Unfold {
            id: below
            readonly property real shownHeight: Math.max(0, Layout.preferredHeight + offset)
            Layout.topMargin: -menu.gap   // of the same group
            transform: Translate { y: powerMode.offset }
            open: menu.choosingPower || menu.leaving
            contentHeight: Theme.menuRowHeight + 16

            Item {
                id: ends
                x: 14 + 5 * menu.joined; y: 2   // the width of the row above
                width: parent.width - 2 * x
                height: Theme.menuRowHeight + 6 + 2 * menu.joined
                opacity: Math.max(0, Math.min(1, 1 - swap.value))
                visible: opacity > 0
                Answer {
                    width: (parent.width - 6) / 2
                    text: "Restart"; asked: menu.sure === text
                    onAway: if (asked) menu.sure = ""
                    onChosen: if (menu.choosingPower) menu.confirm({ name: text, command: ["systemctl", "reboot"] })
                }
                Answer {
                    x: (parent.width + 6) / 2; width: (parent.width - 6) / 2
                    text: "Shut down"; asked: menu.sure === text
                    onAway: if (asked) menu.sure = ""
                    onChosen: if (menu.choosingPower) menu.confirm({ name: text, command: ["systemctl", "poweroff"] })
                }
            }
            Item {
                x: ends.x; y: ends.y; width: ends.width; height: ends.height
                opacity: Math.max(0, Math.min(1, swap.value))
                visible: opacity > 0
                Answer { width: (parent.width - 6) / 2; text: "Cancel"; onChosen: menu.leaving = false }
                Answer {
                    x: (parent.width + 6) / 2; width: (parent.width - 6) / 2
                    text: "Log out now"; silent: true
                    onChosen: if (menu.leaving && Date.now() - menu.askedAt > 400) menu.run(Quickshell.shellDir + "/scripts/logout")
                }
            }
        }
    }

    component Act: Disc { bare: true; action: true }
    component Tool: Act {
        required property var act
        text: act.name
        icon: act.icon
        enabled: Actions.tools === null || act.can()
        onChosen: { menu.later = act; menu.chosen(); }
    }
    component Answer: Item {   // a button with words, in the group it answers
        id: answer
        property string text: ""
        property bool asked: false
        property bool silent: false
        signal chosen()
        signal away()
        property bool picked: false
        readonly property bool takesKeys: true
        readonly property bool pointed: area.containsMouse && !Menus.keyed || picked
        onPointedChanged: if (!pointed) away()
        function press() { if (!silent) Cove.tap(); chosen(); }
        height: parent.height
        QuickSpring { id: lit; quick: true; target: answer.pointed ? 1 : 0 }
        PressSpring { id: push; held: area.pressed; contentSize: answer.width }
        Rectangle { anchors.fill: parent; radius: Theme.controlTileRadius - 1 + menu.joined; color: Theme.highlight; opacity: 0.7 + 0.3 * lit.value }
        Label { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: answer.asked ? answer.text + " now" : answer.text; scale: push.factor; opacity: push.shade }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: answer.press() }
    }
}
