pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property bool enabled: Options.updateNotices
    readonly property bool busy: enabled && phase !== ""
    readonly property string error: resultError
    readonly property var count: result?.count ?? null
    readonly property var checkedAt: result?.checkedAt ?? null
    readonly property string state: !enabled ? "disabled" : busy ? "checking"
        : error ? (result ? "stale" : "unavailable")
        : !result ? "unknown" : count > 0 ? "available" : "current"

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
        if (count < 1 || !Options.ready || Options.stored("updateAnnounced") === signature)
            return;
        if (!Options.set("updateAnnounced", signature))
            return;
        notice.command = ["notify-send", "--app-name=Kyma", "--icon=" + Quickshell.shellPath("common/settings.svg"), "Kyma update",
                          count + (count === 1 ? " new change" : " new changes") + " on GitHub"];
        notice.running = true;
    }

    Process { id: notice }

    function setEnabled(value: bool): bool {
        return Options.set("updateNotices", value);
    }

    function refresh(): bool {
        if (!enabled || phase !== "")
            return false;
        phase = "local";
        local.running = true;
        return true;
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
    }

    function readComparison(output, base) {
        try {
            const data = JSON.parse(output);
            if (data.base_commit?.sha !== base)
                return "response";
            if (data.status === "diverged")
                return "diverged";
            const ahead = data.ahead_by;
            const behind = data.behind_by;
            if (!Number.isSafeInteger(ahead) || !Number.isSafeInteger(behind)
                || ahead < 0 || behind < 0
                || data.status !== (ahead > 0 ? "ahead" : behind > 0 ? "behind" : "identical")
                || (ahead > 0 && behind > 0))
                return "response";
            result = { count: ahead, checkedAt: new Date() };
            announce(base, ahead);
            return "";
        } catch (_) {
            return "response";
        }
    }

    Component.onCompleted: Qt.callLater(refresh)

    Process {
        id: local
        command: ["timeout", "--kill-after=1s", "3s", "git", "--git-dir",
                  Quickshell.shellPath(".git"), "rev-parse", "--verify", "HEAD^{commit}"]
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

    Process {
        id: remote
        property string base
        // GitHub only returns the changed files on the first page.
        command: ["curl", "-q", "--fail", "--silent", "--connect-timeout", "4", "--max-time", "8",
                  "--max-filesize", "1048576", "--header", "Accept: application/vnd.github+json",
                  "https://api.github.com/repos/pedrolourencosilva/kyma/compare/"
                  + base + "...main?per_page=1&page=2"]
        stdout: StdioCollector { id: comparison }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (!root.discardCancelled())
                root.finish(status === 0 && code === 0
                    ? root.readComparison(comparison.text, base) : "query");
        }
    }
}
