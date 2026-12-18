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
    readonly property var categoryTypes: Object.freeze({
        browser: Object.freeze(["browser"]),
        files: Object.freeze(["inode/directory"]),
        images: Object.freeze(["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp"]),
        video: Object.freeze(["video/mp4", "video/x-matroska", "video/webm", "video/quicktime"]),
        text: Object.freeze(["text/plain"])
    })
    readonly property list<string> browserTypes: ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"]
    readonly property var lastChange: change

    // These emulators support the launcher's -e convention.
    readonly property list<string> terminalExecutables: ["kitty", "foot", "alacritty", "ghostty", "konsole", "xterm"]
    readonly property var terminals: applications.filter(app => terminalExecutable(app.id) !== "")
    readonly property string terminalId: Options.stored("terminalId") ?? ""
    readonly property string terminalState: !terminalId ? "automatic"
        : terminals.some(app => app.id === terminalId) ? "set" : "missing"

    property var results: Object.create(null)
    property var queue: []
    property var change: null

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
        return typeof id === "string" && /^[^/\s]+\.desktop$/.test(id);
    }

    function typesFor(category) {
        return Object.prototype.hasOwnProperty.call(categoryTypes, category) ? categoryTypes[category] : [];
    }

    function refreshCategory(category) {
        const types = typesFor(category);
        return types.length > 0 && refresh(category === "browser" ? Array.from(browserTypes) : types);
    }

    function categoryCandidates(category) {
        const types = category === "browser" ? browserTypes : typesFor(category);
        const ids = new Set();
        for (const type of types) {
            for (const id of results[type]?.candidateIds ?? [])
                ids.add(id);
        }
        return applications.filter(app => ids.has(app.id));
    }

    function setDefault(category, id) {
        if (busy)
            return "busy";
        const types = typesFor(category);
        if (types.length === 0)
            return "invalid-category";
        if (!validId(id) || id.startsWith("-") || !applications.some(app => app.id === id))
            return "invalid-app";

        const inspect = `
import json
import sys
from gi.repository import Gio

entry = Gio.DesktopAppInfo.new(sys.argv[1])
print(json.dumps(None if entry is None else list(entry.get_supported_types() or [])))
`;
        queue = [{ action: "inspect", command: ["python3", "-c", inspect, id] }];
        change = { category: category, id: id, error: "", types: {} };
        Qt.callLater(runNext);
        return "";
    }

    function finishInspection(ok, output) {
        let declared = null;
        if (ok) {
            try {
                declared = JSON.parse(output);
            } catch (error) {
                ok = false;
            }
        }
        const { category, id } = change;
        const browser = category === "browser";
        const types = typesFor(category);
        const supported = Array.isArray(declared) ? types.filter(type => browser
            ? browserTypes.some(browserType => declared.includes(browserType))
            : declared.includes(type)) : [];
        if (supported.length === 0) {
            const error = !ok ? "inspect" : declared === null ? "invalid-app" : "unsupported";
            change = Object.assign({}, change, { error: error });
            queue = [];
            return;
        }
        const writes = supported.map(type => ({
            action: "set", key: type,
            command: browser ? ["xdg-settings", "set", "default-web-browser", id]
                : ["xdg-mime", "default", id, type]
        }));
        const reads = supported.map(type => ({
            action: "verify", key: type, command: defaultQuery(type)
        }));
        if (browser)
            reads.push({ action: "check-browser", key: "browser",
                command: ["xdg-settings", "check", "default-web-browser", id] });
        const outcomes = {};
        for (const type of types)
            outcomes[type] = { status: supported.includes(type) ? "pending" : "skipped", id: "" };
        change = Object.assign({}, change, { types: outcomes });
        queue = writes.concat(reads);
        Qt.callLater(runNext);
    }

    function defaultQuery(type) {
        return type === "browser" ? ["xdg-settings", "get", "default-web-browser"]
            : ["xdg-mime", "query", "default", type];
    }

    function refresh(types) {
        if (busy || !Array.isArray(types))
            return false;

        const jobs = [{ key: "browser", command: defaultQuery("browser") }];
        const next = Object.create(null);
        for (const type of new Set(types)) {
            if (typeof type !== "string" || type === "browser")
                continue;
            if (!validType(type)) {
                next[type] = { defaultId: "", error: "unsupported", candidatesError: "unsupported" };
                continue;
            }
            jobs.push({ key: type, command: defaultQuery(type) });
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
        if (job.action === "inspect") {
            finishInspection(ok, output);
            return;
        }
        if (job.action !== "set" && job.action !== "check-browser")
            storeQuery(job, ok, output);
        if (job.action)
            storeOutcome(job, ok, output);
        queue = queue.slice(1);
        if (busy)
            Qt.callLater(runNext);
    }

    function storeOutcome(job, ok, output) {
        const outcome = Object.assign({}, change.types[job.key]);
        if (job.action === "set") {
            if (!ok)
                outcome.status = "set";
        } else if (job.action === "verify") {
            const result = results[job.key];
            outcome.id = result.defaultId;
            if (outcome.status !== "set")
                outcome.status = result.error || (outcome.id === change.id ? "applied" : "mismatch");
        } else if (outcome.status === "applied") {
            outcome.status = !ok ? "query" : output.trim() === "yes" ? "applied" : "mismatch";
        }
        const types = Object.assign({}, change.types);
        types[job.key] = outcome;
        const states = Object.values(types).map(type => type.status);
        const error = queue.length > 1 || states.every(state => state === "applied" || state === "skipped")
            ? "" : states.includes("applied") ? "partial" : "failed";
        change = Object.assign({}, change, { types: types, error: error });
    }

    function storeQuery(job, ok, output) {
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
