pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options

// New versions of sula itself: looked for in its git repository, told in a notice, and installed when asked.
Scope {
    id: root

    readonly property bool enabled: Options.updateNotices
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
    property string current: ""   // the version here, when it has a name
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
        if (!enabled || count < 1 || !Options.ready || Options.stored("updateAnnounced") === signature)
            return;
        if (!Options.set("updateAnnounced", signature))
            return;
        notice.command = ["notify-send", "--app-name=Sula", "--hint=string:desktop-entry:org.quickshell", "Sula update",
                          version !== "" ? "Sula " + version + " is out"
                              : count + (count === 1 ? " new change" : " new changes") + " on GitHub"];
        notice.running = true;
    }

    // Once for each version that leaves something behind
    function announceLeft() {
        if (left.length === 0 || result.count > 0 || !enabled || !Options.ready || Options.stored("updateLeft") === target
            || !Options.set("updateLeft", target)) return;
        leftNotice.running = true;
    }

    Process { id: notice }
    Process {
        id: leftNotice
        command: ["notify-send", "--app-name=Sula", "--hint=string:desktop-entry:org.quickshell", "Finish updating Sula",
                  "Your password is needed. Open About in Settings."]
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
            if (root.installError !== "") { root.installing = false; return; }
            // It stays "Updating…" until the shell starts again. The password first, if a part needs it: refused, the rest is
            // in place all the same, and About offers to finish.
            root.left = said.left ?? [];
            if (root.left.length > 0) root.finishLeft();
            else restart.running = true;
        }
    }

    // What sula has in the system that is still of another version: "login", "charge". Changing it needs the password.
    property var left: []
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

    function setEnabled(value: bool): bool {
        return Options.set("updateNotices", value);
    }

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
            root.current = said?.current ?? "";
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
