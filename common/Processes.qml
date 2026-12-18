import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The user's processes, joined by app. One shell stays open while `running` and reads
// /proc each time it is asked: cheaper than starting a program every time.
Item {
    id: processes

    property bool running: false
    property int cores: 1
    property var apps: ({})      // name -> { cpu (% of the machine), mib, pids, roots, safe, appId }
    property bool ready: false   // two scans done: CPU use is a difference

    function scan() { if (shell.running) shell.write("scan\n"); }
    // The last apps stay, for the list to fold away with, or open with until there are new ones.
    onRunningChanged: {
        known = {}; found = {}; ready = false; scans = 0;
        if (running) Hyprland.refreshToplevels();   // for the process of each window
    }

    property var known: ({})   // pid -> what the last scan saw
    property var found: ({})   // the scan under way
    property real time: 0
    property int scans: 0

    // Closing these would take the session, or sula, down with them.
    readonly property var essential: /^(Hyprland|start-hyprland|Xwayland|systemd|\(sd-pam\)|dbus-|pipewire|wireplumber|xdg-|gnome-keyring|hypr|uwsm)/

    Process {
        id: shell
        running: processes.running
        stdinEnabled: true
        command: ["sh", "-c", `
            sula=$(readlink -f "$1")
            while read -r what files; do
                case $what in
                scan) for d in /proc/[0-9]*; do
                    [ -O $d ] || continue
                    s= m=
                    read -r s < $d/stat
                    read -r m < $d/statm
                    echo "$s|$m"
                done;;
                names) ls -ld $files
                    # Quickshell running one of sula's configs (shell, wallpaper, password prompt) is sula.
                    for f in $files; do
                        case $(readlink $f) in */quickshell|*/qs) ;; *) continue;; esac
                        case " $(tr '\\0' ' ' < "\${f%exe}cmdline") " in
                        *" -c sula "*|*" --config sula "*|*" $1/"*|*" $sula/"*) echo "sula \${f%/exe}";;
                        esac
                    done;;
                esac
                echo $what
            done 2>/dev/null
        `, "sh", Quickshell.shellDir]
        onStarted: processes.scan()
        stdout: SplitParser { onRead: line => processes.take(line) }
    }

    function take(line) {
        if (line === "scan") return finish();
        if (line === "names") return publish();

        const ours = line.match(/^sula \/proc\/(\d+)$/);
        if (ours) {
            if (known[ours[1]]) known[ours[1]].name = "sula";
            return;
        }
        const link = line.match(/\/proc\/(\d+)\/exe -> (.+)$/);
        if (link) {
            const p = known[link[1]];
            const file = link[2].replace(/ \(deleted\)$/, "").replace(/.*\//, "");
            // For programs that run others, and files named after a version, the process's own name.
            if (p && !/^(python|node|java|perl|ruby|electron|wine)|^\d/.test(file)) p.name = file.replace(/-bin$/, "");
            return;
        }
        const end = line.lastIndexOf(")"), bar = line.lastIndexOf("|");
        const f = line.slice(end + 2, bar).split(" "), m = line.slice(bar + 1).split(" ");
        if (end < 0 || f.length < 20 || m.length < 3 || f[0] === "Z") return;
        found[parseInt(line)] = {
            name: line.slice(line.indexOf("(") + 1, end),
            parent: Number(f[1]),
            ticks: Number(f[11]) + Number(f[12]),
            start: f[19],
            mib: Math.max(0, m[1] - m[2]) / 256,   // without what is shared, or it would count many times
            cpu: 0
        };
    }

    function finish() {
        const now = Date.now();
        const capacity = (now - time) / 1000 * 100 * cores;   // in ticks of 1/100 s
        const fresh = [];
        for (const pid in found) {
            const p = found[pid], before = known[pid];
            if (before?.start === p.start) {
                p.name = before.name;
                if (scans > 0) p.cpu = 100 * Math.max(0, p.ticks - before.ticks) / capacity;
            } else fresh.push("/proc/" + pid + "/exe");
        }
        known = found;
        found = {};
        time = now;
        scans++;
        if (fresh.length > 0) shell.write("names " + fresh.join(" ") + "\n");
        else publish();
    }

    function publish() {
        if (scans < 2) return;
        const own = new Set();   // sula and all that it runs under
        for (let pid = Quickshell.processId; known[pid] && !own.has(pid); pid = known[pid].parent) own.add(pid);

        const all = {};
        for (const key in known) {
            const pid = Number(key), p = known[key];
            const app = all[p.name] ?? (all[p.name] = { cpu: 0, mib: 0, pids: [], safe: !essential.test(p.name) });
            app.cpu += p.cpu;
            app.mib += p.mib;
            app.pids.push(pid);
            if (own.has(pid)) app.safe = false;
        }
        // The appId of a window says which app a program is: it finds the desktop entry.
        for (const window of Hyprland.toplevels.values) {
            const ipc = window.lastIpcObject, owner = known[ipc?.pid];
            if (owner && all[owner.name] && !all[owner.name].appId) all[owner.name].appId = window.wayland?.appId ?? ipc.class ?? "";
        }
        for (const name in all) {
            const inside = new Set(all[name].pids);
            all[name].roots = all[name].pids.filter(pid => !inside.has(known[pid].parent));
        }
        ready = true;
        apps = all;
    }
}
