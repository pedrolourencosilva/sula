pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common.options

// New versions of sula itself: looked for in its git repository, and told in a notice or installed, as was chosen.
Scope {
    id: root

    readonly property string mode: Options.updates
    // The version, when a package manager brought sula and updates it: nothing to look for here then
    readonly property string packaged: mark.text().trim()
    FileView { id: mark; path: Quickshell.shellPath("version"); blockLoading: true; printErrors: false }
    readonly property bool enabled: mode !== "off" && packaged === ""
    readonly property bool automatic: mode === "install"
    readonly property bool busy: phase !== ""
    readonly property string error: resultError
    readonly property var count: result?.count ?? null
    readonly property bool found: (count ?? 0) > 0   // also while it looks again
    readonly property var checkedAt: result?.checkedAt ?? null
    readonly property string state: busy ? "checking" : !enabled && !result && !error ? "disabled"
        : error ? (result ? "stale" : "unavailable")
        : !result ? "unknown" : count > 0 ? "available" : "current"

    property string version: ""   // its name, when it has one
    property string target: ""    // the commit it is
    property string current: packaged   // the version here, when it has a name
    property string phase: ""
    property bool cancelled: false
    property var result: null
    property string resultError: ""

    // Looked for once an hour while it is on (and once as it starts); nothing runs when it is off.
    Timer {
        interval: 3600000
        running: root.enabled
        repeat: true
        onTriggered: root.refresh()
    }

    // Said once per base and count, so that a restart does not say it again.
    function announce(base, count) {
        const signature = base + ":" + count;
        if (mode !== "notify" || count < 1 || !Options.ready || Options.stored("updateAnnounced") === signature)
            return;
        if (!Options.set("updateAnnounced", signature))
            return;
        tell("Update available", version !== "" ? "Sula " + version : count + (count === 1 ? " new change" : " new changes"));
    }
    function tell(title, body) {
        Quickshell.execDetached(["notify-send", "--app-name=Sula", "--hint=string:desktop-entry:org.quickshell", title, body]);
    }

    // Once for each version that leaves something behind
    function announceLeft() {
        if (left.length === 0 || result.count > 0 || !enabled || !Options.ready || Options.stored("updateLeft") === target
            || !Options.set("updateLeft", target)) return;
        tell("Update not finished", "Finish it in Settings, under About.");
    }

    // --- by itself ---
    // The shell starts again, so it waits until nobody has touched the computer for a while. A video or a game counts as
    // somebody there. `held` (shell.qml): something open would be lost.
    property bool held: false
    property bool away: watch.item?.isIdle ?? false
    LazyLoader {
        id: watch
        active: root.automatic && root.found
        IdleMonitor { timeout: 300 }
    }
    property double tried: 0   // the check it last tried after: once for each
    readonly property bool due: automatic && found && away && !held && !busy && !installing && error !== "local"
        && Options.ready && checkedAt !== null && checkedAt.getTime() !== tried
    onDueChanged: if (due) Qt.callLater(installAlone)
    property bool alone: false
    function installAlone() {
        if (!due) return;
        tried = checkedAt.getTime();
        // Written before: the shell that says it was done is the next one
        alone = Options.set("updateInstalled", target) && install();
    }
    // What stops it is said once for each version
    function announceFailed() {
        if (Options.stored("updateFailed") === target || !Options.set("updateFailed", target)) return;
        tell("Update not installed", installError === "requirements" ? "It needs " + missing.join(" and ") + "."
            : "Check for changes to local Sula files.");
    }
    function announceInstalled(head) {
        if (!Options.ready || Options.stored("updateInstalled") !== head || !Options.unset("updateInstalled")) return;
        const finish = left.length > 0 && Options.set("updateLeft", head);
        tell("Sula was updated", (current !== "" ? "Version " + current + " is installed." : "The latest version is installed.")
            + (finish ? " To finish, open Settings, under About." : ""));
    }

    // The button: bring in what the check found (only if it goes straight on top of this copy and
    // touches nothing of yours), then start the shell again. Nothing is asked and nothing is forced.
    property bool installing: false
    property string installError: ""   // "merge", or "requirements": what it needs is `missing`
    property var missing: []   // as it is said: "Quickshell 0.4 or later"
    function install(): bool {
        if (!found || installing || error === "local")
            return false;
        installing = true;
        installError = "";
        if (phase === "")   // else as it ends looking: see finish()
            bring.running = true;
        return true;
    }
    Process {
        id: bring
        command: ["timeout", "--kill-after=1s", "90s", "python3", Quickshell.shellPath("scripts/sula"), "update", "--install", root.target]
        stdout: StdioCollector { id: brought }
        stderr: StdioCollector {}
        onExited: {
            let said = null;
            try { said = JSON.parse(brought.text); } catch (e) {}
            root.missing = said?.missing ?? [];
            root.installError = said ? said.error : "merge";
            const alone = root.alone;
            root.alone = false;
            if (root.installError !== "") {
                root.installing = false;
                if (alone) { Options.unset("updateInstalled"); root.announceFailed(); }
                return;
            }
            // It stays "Updating…" until the shell starts again. The password first, if a part needs it: refused, the rest is
            // in place all the same, and About offers to finish.
            // By itself, nobody is there to give a password: the next shell says that there is something to finish.
            root.left = said.left ?? [];
            if (root.left.length > 0 && !alone) root.finishLeft();
            else restart.running = true;
        }
    }

    // What sula has in the system that is still of another version: "login", "charge". Changing it needs the password.
    property var left: []
    readonly property bool unfinished: left.length > 0 && !found && !installing   // only that is missing
    property bool finishing: false
    function finishLeft() {
        if (finishing || left.length === 0) return;
        finishing = true;
        rest.running = true;
    }
    Process {
        id: rest
        command: ["python3", Quickshell.shellPath("scripts/sula"), "update", "--left"]
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            root.finishing = false;
            if (code === 0) root.left = [];
            if (root.installing) restart.running = true;
        }
    }

    // On its own, so that it outlives the shell it ends.
    Process {
        id: restart
        command: ["setsid", "-f", Quickshell.shellPath("scripts/restart")]
    }

    function setMode(value: string): bool { return Options.setUpdates(value); }

    function refresh(manual = false) {
        if ((!enabled && !manual) || phase !== "" || installing)
            return false;
        installError = "";
        phase = "remote";
        looking.running = true;
        return true;
    }

    // For who comes to see: looks by itself, unless it just did.
    function look() {
        if (!checkedAt || error !== "" || Date.now() - checkedAt.getTime() > 60000)
            refresh(true);
    }

    onEnabledChanged: {
        if (enabled) {
            Qt.callLater(refresh);
        } else {
            result = null;
            resultError = "";
            cancelled = phase !== "";
            looking.running = false;
            version = "";
        }
    }

    function discardCancelled() {
        if (!cancelled)
            return false;
        cancelled = false;
        phase = "";
        if (enabled)
            Qt.callLater(refresh);
        return true;
    }

    function finish(reason) {
        resultError = reason;
        phase = "";
        if (!installing)
            return;
        if (found && reason !== "local")
            bring.running = true;
        else
            installing = false;
    }

    Component.onCompleted: Qt.callLater(refresh)

    // By the program of the `sula` command (scripts/setup/update.py): through git, so that it works with a private repository
    // (the ssh key) as with a public one. Nothing is asked of the user, and it gives up on its own.
    Process {
        id: looking
        command: ["timeout", "--kill-after=1s", "40s", "python3", Quickshell.shellPath("scripts/sula"), "update", "--json"]
        stdout: StdioCollector { id: looked }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (root.discardCancelled())
                return;
            let said = null;
            try { said = JSON.parse(looked.text); } catch (e) {}
            if (Array.isArray(said?.left)) root.left = said.left;
            root.current = said?.current || root.packaged;
            if (said?.head) root.announceInstalled(said.head);
            if (!said || status !== 0 || code !== 0) { root.finish("query"); return; }
            if (said.error) { root.finish(said.error); return; }
            if (!Number.isInteger(said.count) || !/^[0-9a-f]{40}$/.test(said.target)) { root.finish("response"); return; }
            root.result = { count: said.count, checkedAt: new Date() };
            root.version = said.version;
            root.target = said.target;
            root.finish("");
            root.announce(said.target, said.count);
            root.announceLeft();
        }
    }
}
