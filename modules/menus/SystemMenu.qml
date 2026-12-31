import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.common
import qs.pieces
import qs.services

// CPU, graphics, temperature and memory; more behind a line; and the apps that use the most.
// What the computer does not have is left out.
Item {
    id: menu

    property bool more: false      // swap, disk and network
    property bool listing: false   // the apps
    property var clicked: null     // app whose right-click menu is open
    readonly property var popup: contextMenu   // read by MenuHost

    property int cpu: -1       // in %; -1 = not known yet
    property int gpu: -1
    property string disk: ""
    property string network: ""
    property var order: []     // names of the apps in the list
    readonly property int listLength: 6

    property alias apart: sections.apart
    readonly property var plates: sections.plates
    Sections {
        id: sections
        width: menu.width
        ends: {
            const first = moreLine.y + moreLine.height + moreList.shown;
            return [first, first + gap + Theme.menuRowHeight + appList.shown];
        }
    }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: column.implicitHeight + 20

    Component.onCompleted: Sensors.watchers++
    Component.onDestruction: Sensors.watchers--

    // --- readings ---
    function read() {
        cpuFile.reload();
        if (gpuFile.path != "") gpuFile.reload();
        if (more) netFile.reload();
        processes.scan();
    }
    Connections { target: Sensors; function onTicked() { menu.read(); } }
    // CPU and network are differences between two readings: the second one comes soon, so
    // that they are there by the time the menu has opened.
    Timer { id: soon; interval: 300; running: true; onTriggered: menu.read() }

    FileView {
        id: cpuFile
        property var last: null
        path: "/proc/stat"
        onLoaded: {
            const t = text();
            const n = t.slice(0, t.indexOf("\n")).trim().split(/\s+/).slice(1, 9).map(Number);
            const total = n.reduce((a, b) => a + b, 0), idle = n[3] + n[4];
            if (last && total > last.total)
                menu.cpu = Math.round(100 * (1 - (idle - last.idle) / (total - last.total)));
            last = { total, idle };
            processes.cores = t.match(/^cpu\d/gm)?.length ?? 1;
        }
    }
    FileView {
        id: gpuFile
        path: Sensors.gpuPath
        printErrors: false
        onLoaded: menu.gpu = Number(text())
        onLoadFailed: menu.gpu = -1
    }
    FileView {
        id: netFile
        property var last: null
        path: menu.more ? "/proc/net/dev" : ""
        onLoaded: {
            const names = Networking.devices.values.filter(d => d.connected).map(d => d.name);
            let down = 0, up = 0;
            for (const line of text().split("\n")) {
                const [name, rest] = line.split(":");
                if (!rest || !names.includes(name.trim())) continue;
                const n = rest.trim().split(/\s+/).map(Number);
                down += n[0];
                up += n[8];
            }
            const time = Date.now(), key = names.join();
            if (names.length === 0) menu.network = "";
            else if (last?.key === key && time > last.time) {
                const speed = (now, before) => menu.speed(Math.max(0, now - before) * 1000 / (time - last.time));
                menu.network = "↓ " + speed(down, last.down) + "   ↑ " + speed(up, last.up);
            }
            last = { down, up, time, key };
        }
    }
    Process {   // only a program can tell the space left
        running: menu.more
        command: ["df", "-Pk", Quickshell.env("HOME")]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                const n = text.trim().split("\n").pop().match(/\s(\d+)\s+(\d+)\s+(\d+)\s+\d+%/);
                if (n) menu.disk = Math.round(n[2] / 1048576) + " of " + Math.round(n[1] / 1048576) + " GiB";
            }
        }
    }
    onMoreChanged: { netFile.last = null; if (more) soon.restart(); }
    onListingChanged: if (listing) soon.restart()

    function speed(bytes) {
        return bytes >= 1e6 ? (bytes / 1e6).toFixed(1) + " MB/s" : Math.round(bytes / 1e3) + " kB/s";
    }
    function size(mib) {
        return mib >= 1024 ? (mib / 1024).toFixed(1) + " GiB" : Math.round(mib) + " MiB";
    }

    // --- apps ---
    Processes {
        id: processes
        running: menu.listing
        onAppsChanged: menu.arrange()
    }
    // The apps using the most memory first. Readings still update while the pointer is over the
    // list; keep the rows in place so the app under it does not change before a click.
    function arrange() {
        if (order.length > 0 && (pointer.hovered || contextMenu.open)) return;
        const all = processes.apps;
        order = Object.keys(all).sort((a, b) => all[b].mib - all[a].mib).slice(0, listLength);
    }
    function nameOf(app) { return AppNames.of(processes.apps[app]?.appId ?? "", app); }
    function end(name, force) {
        const app = processes.apps[name];
        if (!processes.ready || !app?.safe) return;
        // Asked to quit, the first process takes the others with it, in its own order.
        Quickshell.execDetached(["kill", force ? "-KILL" : "-TERM", ...(force ? app.pids : app.roots)]);
    }

    ColumnLayout {
        id: column
        x: 16; y: 10
        width: parent.width - 32
        spacing: 0

        Stat {
            icon: Icons.cpu
            text: "CPU"
            value: menu.cpu < 0 ? "" : menu.cpu + "%"
        }
        Stat {
            visible: Sensors.gpuPath !== "" && menu.gpu >= 0
            icon: Icons.gpu
            text: "GPU"
            value: menu.gpu + "%"
        }
        Stat {
            visible: Sensors.degrees > 0
            icon: Icons.temperature
            text: "Temperature"
            value: Sensors.degrees + "°"
            alert: Sensors.degrees >= 90
        }
        Stat {
            icon: Icons.memory
            text: "Memory"
            value: Sensors.usedGib.toFixed(1) + " of " + Sensors.totalGib.toFixed(1) + " GiB"
            alert: Sensors.usedGib > 0.95 * Sensors.totalGib
        }
        MenuRow {
            icon: Icons.more
            id: moreLine
            text: "Disk and network"
            arrow: true
            turned: menu.more
            onChosen: menu.more = !menu.more
        }
        Unfold {
            id: moreList
            open: menu.more
            contentHeight: details.implicitHeight

            ColumnLayout {
                id: details
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                Stat {
                    visible: Sensors.swapTotalGib > 0
                    text: "Swap"
                    value: Sensors.swapUsedGib.toFixed(1) + " of " + Sensors.swapTotalGib.toFixed(1) + " GiB"
                }
                Stat { text: "Disk"; value: menu.disk }
                Stat {
                    visible: Networking.devices.values.some(d => d.connected)
                    text: "Network"
                    value: menu.network
                }
            }
        }

        MenuRow {
            Layout.topMargin: sections.gap
            transform: Translate { y: moreList.offset }
            icon: Icons.apps
            text: "Apps"
            arrow: true
            turned: menu.listing
            onChosen: menu.listing = !menu.listing
        }
        Unfold {
            id: appList
            transform: Translate { y: moreList.offset }
            open: menu.listing
            contentHeight: menu.listLength * Theme.menuRowHeight

            ColumnLayout {
                id: rows
                x: 8 + Theme.menuIndent
                width: parent.width - x - 8
                spacing: 0
                // The apps take a moment to be known, and then come out from under the line.
                opacity: Math.max(0, Math.min(1, arrival.value))
                transform: Translate { y: (arrival.still(1) - 1) * Theme.menuRowHeight }
                Spring { id: arrival; target: menu.order.length > 0 ? 1 : 0 }
                HoverHandler { id: pointer; margin: 8 }
                Repeater {
                    model: ScriptModel { values: menu.order }
                    AppRow {}
                }
            }
        }
    }

    ContextMenu {
        id: contextMenu
        area: menu
        commands: ["Quit", "Force quit"]
        symbol: Icons.apps
        onChosen: command => menu.end(menu.clicked, command === "Force quit")
        onOpenChanged: if (!open) menu.clicked = null
    }
    ContextCatcher {   // another app opens its own at once; the same one only closes it
        menu: contextMenu
        opens: (x, y) => {
            const p = mapToItem(rows, x, y);
            if (!menu.listing || p.x < -8 || p.x >= rows.width + 8) return false;
            const row = rows.childAt(rows.width / 2, p.y);
            return row !== null && row.clickable === true && !row.active;
        }
    }

    component Stat: RowLayout {
        id: stat
        property string icon: ""
        property string text: ""
        property string value: ""
        property bool alert: false

        Layout.fillWidth: true
        Layout.preferredHeight: Theme.menuRowHeight
        spacing: 10

        Icon {
            path: stat.icon
            Layout.preferredWidth: width
            Layout.preferredHeight: height
        }
        Label { text: stat.text; Layout.fillWidth: true }
        Label {
            text: stat.value
            color: stat.alert ? Theme.alert : Theme.dimmed
            Layout.rightMargin: 2
        }
    }

    component AppRow: MenuRow {
        id: row
        required property string modelData
        readonly property var app: processes.apps[modelData] ?? null   // null = it has ended

        tapSound: false
        clickable: app?.safe ?? false
        active: menu.clicked === modelData
        onChosen: ask(at.x, at.y)   // there is nothing else to do with it
        onRightClicked: (x, y) => ask(x, y)
        function ask(x, y) {
            if (!app?.safe) return;
            const p = row.mapToItem(menu, x, y), key = modelData;
            contextMenu.next(() => {
                menu.clicked = key;
                contextMenu.title = menu.nameOf(key);
                contextMenu.show(p.x, p.y);
            });
        }

        RowLayout {
            anchors { fill: parent; rightMargin: 2 }
            spacing: 8
            Label {
                text: menu.nameOf(row.modelData)
                color: row.app ? Theme.text : row.dimmedInk
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Label {
                text: row.app ? Math.round(row.app.cpu) + "%" : ""
                color: row.dimmedInk
            }
            Label {
                text: row.app ? menu.size(row.app.mib) : ""
                color: row.dimmedInk
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 58
            }
        }
    }
}
