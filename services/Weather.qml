pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.options

// The weather, from Open-Meteo (scripts/weather), for the bar and the widgets. Asked at most every half
// hour, only while one of them is in use and somebody is at the computer. The last answer is kept, also
// between sessions: without a network its hours still say what was foreseen for now.
Singleton {
    id: root

    property int widgets: 0   // on the desktop
    readonly property bool wanted: BarLayout.isPlaced("weather") || widgets > 0

    // --- where ---
    // Chosen by hand, or null: the city that names the system's time zone (Pedro, 2026-12-23). Never by IP.
    readonly property var place: {
        const one = choices.current.place;
        return one && typeof one.name === "string" && Number.isFinite(one.latitude) && Number.isFinite(one.longitude) ? one : null;
    }
    readonly property string key: place ? place.latitude + "," + place.longitude : "zone"
    readonly property string name: place?.name ?? answer?.name ?? ""
    readonly property bool placeless: !place && error === "place"   // the time zone has no city: one has to be chosen
    function choose(one) {
        choices.save({ place: one ? { name: one.name, latitude: one.latitude, longitude: one.longitude } : undefined });
    }

    // --- what ---
    readonly property var answer: state.kept?.key === key ? state.kept.answer : null
    readonly property real askedAt: answer ? state.kept.at : 0
    property string error: ""   // of the last attempt: "network", "answer", "place"
    readonly property bool asking: worker.running
    readonly property int age: answer ? Math.max(0, Math.floor((clock.date.getTime() - askedAt) / 60000)) : 0   // minutes
    readonly property bool old: age >= 90

    readonly property real hour: Math.floor(clock.date.getTime() / 3600000) * 3600   // the one it is, in s
    readonly property var hours: answer?.hours.filter(one => one.at >= hour) ?? []   // from this one on
    readonly property var days: answer?.days.filter(one => one.at + 86400 > clock.date.getTime() / 1000) ?? []   // from today on
    // What was measured, while it is recent; then what was foreseen for this hour.
    readonly property var now: !answer ? null : age < 60 ? answer.current : hours[0] ?? null
    readonly property bool known: now !== null

    SystemClock { id: clock; enabled: root.wanted; precision: SystemClock.Minutes; onDateChanged: root.refresh() }

    // --- how it is told ---
    function degrees(celsius) {
        const value = Math.round(ModuleOptions.fahrenheit ? celsius * 1.8 + 32 : celsius);
        return (value === 0 ? 0 : value) + "°";   // no "-0"
    }
    function there(at) { return new Date((at + (answer?.offset ?? 0)) * 1000); }   // its UTC fields are the time in that place
    function hourName(at) {
        const n = there(at).getUTCHours();
        return ModuleOptions.twelveHour ? (n % 12 || 12) + (n < 12 ? " AM" : " PM") : String(n).padStart(2, "0");
    }
    function dayName(at) { return Qt.locale().dayName(there(at).getUTCDay(), Locale.LongFormat); }
    function icon(code, day) {   // the codes of the WMO
        if (code <= 1) return day ? Icons.sunny : Icons.sleep;
        if (code === 2) return day ? Icons.partlyCloudy : Icons.partlyCloudyNight;
        if (code === 3) return Icons.cloud;
        if (code <= 48) return Icons.fog;
        if (code >= 95) return Icons.thunderstorm;
        if (code >= 71 && code <= 77 || code === 85 || code === 86) return Icons.snow;
        return Icons.rain;
    }
    function words(code) {
        if (code === 0) return "Clear";
        if (code === 1) return "Mostly clear";
        if (code === 2) return "Partly cloudy";
        if (code === 3) return "Cloudy";
        if (code <= 48) return "Fog";
        if (code <= 57) return "Drizzle";
        if (code === 66 || code === 67) return "Freezing rain";
        if (code <= 65) return "Rain";
        if (code <= 77) return "Snow";
        if (code <= 82) return "Showers";
        if (code <= 86) return "Snow showers";
        return "Thunderstorm";
    }

    // --- when it is asked ---
    readonly property int every: 30 * 60000
    readonly property bool away: watch.item?.isIdle ?? false
    readonly property bool ready: choices.ready && state.loaded
    onReadyChanged: refresh()
    onWantedChanged: refresh()
    onAwayChanged: refresh()
    onKeyChanged: { error = ""; state.failures = 0; state.tried = 0; Qt.callLater(refresh); }

    // Asked again every minute by the clock, which also notices that the computer slept.
    function refresh() {
        if (!ready || !wanted || away || worker.running) return;
        const wait = state.failures > 0 ? Math.min(every, 5 * 60000 * state.failures) : every;
        const left = Math.max(askedAt, state.tried) + wait - Date.now();
        if (left > 0 && left <= wait) return;   // more than that: the clock was changed
        state.tried = Date.now();
        worker.about = key;
        worker.input = JSON.stringify({ action: "forecast", place: place });
        worker.running = true;
    }
    function retry() { if (error !== "") { state.failures = 0; state.tried = 0; refresh(); } }   // the menu was opened
    // Nobody there for ten minutes: it waits, and is asked on their return.
    LazyLoader {
        id: watch
        active: root.wanted
        IdleMonitor { timeout: 600 }
    }

    QtObject {
        id: state
        property var kept: null     // { key, at, answer }
        property bool loaded: false
        property real tried: 0
        property int failures: 0
    }

    component Worker: Process {
        property string input: ""
        command: ["timeout", "--kill-after=1s", "20s", "python3", "-I", Quickshell.shellPath("scripts/weather")]
        stdinEnabled: true
        onStarted: { write(input + "\n"); stdinEnabled = false; }
        stdout: StdioCollector { id: output }
        stderr: StdioCollector {}
        function result(code) {
            stdinEnabled = true;
            try { if (code === 0) return JSON.parse(output.text); } catch (_) {}
            return { error: "network" };
        }
    }
    Worker {
        id: worker
        property string about: ""
        onExited: code => {
            const result = worker.result(code);
            if (about === root.key) {
                root.error = result.error ?? "";
                state.failures = result.error ? state.failures + 1 : 0;
                if (!result.error) {
                    state.kept = { key: about, at: Date.now(), answer: result };
                    cache.setText(JSON.stringify(state.kept));
                }
            }
            Qt.callLater(root.refresh);
        }
    }

    // --- looking for a city ---
    property var found: null      // null: nothing was looked for
    property string problem: ""
    readonly property bool searching: finder.running || finder.next !== ""
    function find(name) {
        finder.next = name.trim();
        if (finder.next.length < 2) { finder.next = ""; found = null; problem = ""; return; }
        finder.go();
    }
    Worker {
        id: finder
        property string next: ""
        property string last: ""
        function go() {
            if (running || next === "") return;
            last = next;
            next = "";
            input = JSON.stringify({ action: "search", name: last, language: Qt.locale().name.slice(0, 2) });
            running = true;
        }
        onExited: code => {
            const result = finder.result(code);
            if (next === "") {
                root.found = result.places ?? [];
                root.problem = result.error ? "No connection" : root.found.length === 0 ? "No city with that name" : "";
            }
            Qt.callLater(go);
        }
    }

    ChoicesFile {
        id: choices
        path: Quickshell.env("HOME") + "/.config/sula/weather.json"
    }
    FileView {
        id: cache
        path: Quickshell.cachePath("weather.json")
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const kept = JSON.parse(text());
                if (Array.isArray(kept.answer.hours) && Array.isArray(kept.answer.days) && kept.answer.current) state.kept = kept;
            } catch (_) {}
            state.loaded = true;
        }
        onLoadFailed: state.loaded = true
    }
}
