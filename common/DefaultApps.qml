pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // Keep freedesktop IDs at the public boundary, including the .desktop suffix.
    readonly property var applications: DesktopEntries.applications.values
        .filter(entry => !entry.noDisplay)
        .map(entry => ({ id: entry.id + ".desktop", name: entry.name, icon: entry.icon }))
        .sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id))

    readonly property bool busy: queue.length > 0

    // These emulators support the launcher's -e convention.
    readonly property list<string> terminalExecutables: ["kitty", "foot", "alacritty", "ghostty", "konsole", "xterm"]
    readonly property var terminals: applications.filter(app => terminalExecutable(app.id) !== "")
    readonly property string terminalId: Options.stored("terminalId") ?? ""
    readonly property string terminalState: !terminalId ? "automatic"
        : terminals.some(app => app.id === terminalId) ? "set" : "missing"

    property var results: Object.create(null)
    property var queue: []

    function terminalExecutable(id) {
        const executable = DesktopEntries.byId(id.slice(0, -8))?.command[0] ?? "";
        const name = executable.split("/").pop();
        return (executable === name || executable.startsWith("/")) && terminalExecutables.includes(name)
            ? executable : "";
    }

    function setTerminal(id) {
        return terminals.some(app => app.id === id) && Options.set("terminalId", id);
    }

    function resetTerminal() {
        return Options.unset("terminalId");
    }

    function terminalCommand(command) {
        const selected = terminalState === "set" ? terminalExecutable(terminalId) : "";
        return ["sh", "-c", `
            selected=$1
            shift
            command -v xdg-terminal-exec >/dev/null && exec xdg-terminal-exec "$@"
            for terminal in "$selected" "$TERMINAL" ${terminalExecutables.join(" ")}; do
                case "$terminal" in ""|-*) continue ;; esac
                command -v "$terminal" >/dev/null && exec "$terminal" -e "$@"
            done
            exit 127
        `, "sh", selected, ...command];
    }

    function validType(type) {
        return typeof type === "string" && /^[a-z0-9][a-z0-9!#$&^_.+-]*\/[a-z0-9][a-z0-9!#$&^_.+-]*$/i.test(type);
    }

    function validId(id) {
        return /^[^/\s]+\.desktop$/.test(id);
    }

    function refresh(types) {
        if (busy || !Array.isArray(types))
            return false;

        const jobs = [{ key: "browser", command: ["xdg-settings", "get", "default-web-browser"] }];
        const next = Object.create(null);
        for (const type of new Set(types)) {
            if (typeof type !== "string" || type === "browser")
                continue;
            if (!validType(type)) {
                next[type] = { defaultId: "", error: "unsupported", candidatesError: "unsupported" };
                continue;
            }
            jobs.push({ key: type, command: ["xdg-mime", "query", "default", type] });
            jobs.push({ key: type, candidates: true, command: ["gio", "mime", type] });
        }
        results = next;
        queue = jobs;
        Qt.callLater(runNext);
        return true;
    }

    function runNext() {
        if (!busy)
            return;
        // The wrapper reports missing tools as exit failures and bounds slow helpers.
        query.command = ["timeout", "--kill-after=1s", "5s", ...queue[0].command];
        query.running = true;
    }

    function finish(ok, output) {
        const job = queue[0];
        const result = Object.assign({}, results[job.key]);
        if (job.candidates) {
            // In the C locale, both association lists indent desktop IDs with a tab.
            const ids = output.split("\n").filter(line => line.startsWith("\t")).map(line => line.trim());
            result.candidateIds = ok ? Array.from(new Set(ids.filter(validId))) : [];
            result.candidatesError = ok ? "" : "query";
        } else {
            const id = output.trim();
            const valid = ok && (id === "" || validId(id));
            result.defaultId = valid ? id : "";
            result.error = valid ? "" : "query";
        }
        const next = Object.assign(Object.create(null), results);
        next[job.key] = result;
        results = next;
        queue = queue.slice(1);
        if (busy)
            Qt.callLater(runNext);
    }

    function handler(type) {
        const result = (typeof type === "string") ? results[type] : null;
        if (!result)
            return null;

        const id = result.defaultId;
        const entry = id ? DesktopEntries.byId(id.slice(0, -8)) : null;
        const state = result.error || (entry ? "set" : id ? "missing" : "none");
        const ids = result.candidateIds ?? [];
        return {
            id: id,
            name: entry?.name ?? "",
            state: state,
            candidates: applications.filter(app => ids.includes(app.id)),
            candidatesError: result.candidatesError ?? ""
        };
    }

    function group(types) {
        if (busy || types.length === 0)
            return { state: "unknown", id: "" };

        const entries = types.map(handler);
        if (entries.some(entry => !entry))
            return { state: "unknown", id: "" };
        if (entries.some(entry => entry.state === "unsupported" || entry.state === "query"))
            return { state: "unavailable", id: "" };

        const first = entries[0];
        if (entries.some(entry => entry.id !== first.id || entry.state !== first.state))
            return { state: "mixed", id: "" };
        return { state: first.state, id: first.id };
    }

    Process {
        id: query
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { id: output }
        onExited: (code, status) => root.finish(code === 0 && status === 0, output.text)
    }
}
