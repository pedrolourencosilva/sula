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

    property string version: ""   // of the newest tag over there, when it has one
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

    Process { id: notice }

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
            needs.running = true;
        return true;
    }

    // What the new version cannot run without (its `requirements`), against what is here: the Quickshell on the disk, which is
    // the one the restart takes, and the Hyprland that is running. A version that cannot be read stops nothing.
    Process {
        id: needs
        command: ["timeout", "--kill-after=1s", "8s", "sh", "-c", `
            git --git-dir "$1" show origin/main:requirements 2>/dev/null | grep -E '^[a-z0-9_-]+( [0-9][0-9.]*)?$' | while read -r name version; do
                case $name in
                    quickshell) said=$(qs --version 2>/dev/null) ;;
                    hyprland) said=$(hyprctl version 2>/dev/null) ;;
                    *) command -v "$name" >/dev/null || { echo "$name - $version"; continue; }
                       said=$([ -z "$version" ] || "$name" --version 2>/dev/null </dev/null) ;;
                esac
                echo "$name $(printf '%s' "$said" | grep -oEm1 '[0-9]+\\.[0-9][0-9.]*' | head -n 1 | grep . || echo '?') $version"
            done
        `, "sh", Quickshell.shellPath(".git")]
        stdout: StdioCollector { id: asked }
        stderr: StdioCollector {}
        onExited: {
            root.missing = asked.text.split("\n").map(line => line.trim().split(" ")).filter(([name, has, wants]) =>
                has === "-" || has && has !== "?" && wants && root.older(has, wants))
                .map(([name, has, wants]) => (root.titles[name] ?? name) + (wants ? " " + wants + " or later" : ""));
            if (root.missing.length > 0) {
                root.installing = false;
                root.installError = "requirements";
                return;
            }
            merge.running = true;
        }
    }
    readonly property var titles: ({ quickshell: "Quickshell", hyprland: "Hyprland", python3: "Python 3" })
    function older(one, other) {   // by numbers: 0.10 comes after 0.9
        const a = one.split(".").map(Number), b = other.split(".").map(Number);
        for (let i = 0; i < Math.max(a.length, b.length); i++)
            if ((a[i] || 0) !== (b[i] || 0)) return (a[i] || 0) < (b[i] || 0);
        return false;
    }

    Process {
        id: merge
        command: ["timeout", "--kill-after=1s", "20s", "git", "--git-dir", Quickshell.shellPath(".git"),
                  "--work-tree", Quickshell.shellDir, "merge", "--ff-only", "--quiet", "origin/main"]
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (status !== 0 || code !== 0) {
                root.installing = false;
                root.installError = "merge";
                return;
            }
            restart.running = true;   // it stays "Updating…" until then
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
        phase = "local";
        local.running = true;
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
            local.running = false;
            remote.running = false;
            counting.running = false;
            tag.running = false;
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
            needs.running = true;
        else
            installing = false;
    }

    // How many changes the remote has that this copy has not: whatever is only here is not news.
    function readCount(output, base) {
        const text = output.trim();
        if (!/^[0-9]{1,9}$/.test(text))
            return "response";
        result = { count: Number(text), checkedAt: new Date() };
        return "";
    }

    Component.onCompleted: Qt.callLater(refresh)

    Process {
        id: local
        command: ["timeout", "--kill-after=1s", "3s", "sh", "-c", `
            test "$(git --git-dir "$1" symbolic-ref --short HEAD)" = main &&
            git --git-dir "$1" remote get-url origin >/dev/null &&
            git --git-dir "$1" rev-parse --verify 'HEAD^{commit}'
        `, "sh", Quickshell.shellPath(".git")]
        stdout: StdioCollector { id: head }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (root.discardCancelled())
                return;
            const sha = head.text.trim();
            if (status !== 0 || code !== 0 || !/^[0-9a-f]{40}$/.test(sha)) {
                root.finish("local");
                return;
            }
            remote.base = sha;
            root.phase = "remote";
            remote.running = true;
        }
    }

    // Through git, so that it works with a private repository (the ssh key) as with a public one.
    // Nothing is asked of the user: no prompt, and it gives up on its own.
    Process {
        id: remote
        property string base
        environment: ({ GIT_TERMINAL_PROMPT: "0", GIT_SSH_COMMAND: "ssh -o BatchMode=yes -o ConnectTimeout=5" })
        command: ["timeout", "--kill-after=1s", "20s", "git", "--git-dir", Quickshell.shellPath(".git"),
                  "fetch", "--quiet", "origin", "main"]
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (root.discardCancelled())
                return;
            if (status !== 0 || code !== 0) {
                root.finish("query");
                return;
            }
            root.phase = "count";
            counting.running = true;
        }
    }

    Process {
        id: counting
        command: ["timeout", "--kill-after=1s", "3s", "git", "--git-dir", Quickshell.shellPath(".git"),
                  "rev-list", "--count", "HEAD..origin/main"]
        stdout: StdioCollector { id: counted }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (root.discardCancelled())
                return;
            const failure = status === 0 && code === 0 ? root.readCount(counted.text, remote.base) : "query";
            if (failure !== "" || root.count === 0) {
                root.version = "";
                root.finish(failure);
                return;
            }
            root.phase = "version";
            tag.running = true;
        }
    }

    // Its name, if it has one: "v0.2.0" says "0.2.0". Without tags the count has to do.
    Process {
        id: tag
        command: ["timeout", "--kill-after=1s", "3s", "git", "--git-dir", Quickshell.shellPath(".git"),
                  "describe", "--tags", "--abbrev=0", "origin/main"]
        stdout: StdioCollector { id: tagged }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (root.discardCancelled())
                return;
            const name = tagged.text.trim().replace(/^v/, "");
            root.version = status === 0 && code === 0 && /^[0-9A-Za-z][0-9A-Za-z._+-]{0,31}$/.test(name) ? name : "";
            root.finish("");
            root.announce(remote.base, root.count);
        }
    }
}
