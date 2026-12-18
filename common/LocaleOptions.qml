pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property var locales: state.locales
    readonly property bool ready: state.discovered && !state.discoveryError && state.loaded && !state.loadError
    readonly property bool saving: state.pending !== null
    readonly property string error: state.discoveryError || state.loadError || state.saveError
    readonly property string language: state.saved.language
    readonly property string region: state.saved.region
    readonly property string activation: "next-login"
    readonly property int firstWeekday: Options.calendarFirstWeekday ?? Qt.locale().firstDayOfWeek

    // An empty selection inherits the session's default for that category.
    function setLocales(language, region) {
        if (!ready || saving) return false;
        if (!state.supported(language) || !state.supported(region)) {
            state.saveError = "unsupported";
            return false;
        }
        state.saveError = "";
        if (language === root.language && region === root.region) return true;
        state.pending = { language, region };
        prepare.running = true;
        return true;
    }

    function setFirstWeekday(day) {
        return Options.set("calendarFirstWeekday", day);
    }

    function resetFirstWeekday() {
        return Options.unset("calendarFirstWeekday");
    }

    function refreshLocales() {
        discover.running = true;
    }

    QtObject {
        id: state
        readonly property string directory: Quickshell.env("HOME") + "/.config/environment.d"
        readonly property string path: directory + "/sula-locale.conf"
        readonly property string header: "# Locale overrides managed by sula.\n"
        readonly property var regionKeys: ["LC_NUMERIC", "LC_TIME", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"]
        readonly property var empty: ({ language: "", region: "" })
        property var saved: empty
        property var pending: null
        property var locales: []
        property bool loaded: false
        property bool discovered: false
        property string discoveryError: ""
        property string loadError: ""
        property string saveError: ""

        function safeName(name) {
            return typeof name === "string" && /^[A-Za-z0-9][A-Za-z0-9_.@-]*$/.test(name);
        }

        function supported(name) {
            return name === "" || locales.includes(name);
        }

        function format(selection) {
            let text = header;
            if (selection.language) text += "LC_MESSAGES=" + selection.language + "\n";
            if (selection.region) {
                for (const key of regionKeys) text += key + "=" + selection.region + "\n";
            }
            return text;
        }

        function accept(text) {
            const language = /^LC_MESSAGES=(.*)$/m.exec(text)?.[1] ?? "";
            const region = /^LC_NUMERIC=(.*)$/m.exec(text)?.[1] ?? "";
            const selection = { language, region };
            if ((language && !safeName(language)) || (region && !safeName(region))
                || (text !== "" && text !== format(selection))) {
                loadError = "invalid";
                return;
            }
            saved = selection;
            loadError = "";
            loaded = true;
        }

        function finish(ok) {
            if (ok) saved = pending;
            saveError = ok ? "" : "write";
            pending = null;
            source.reload();
        }
    }

    FileView {
        id: source
        path: state.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: state.accept(text())
        onLoadFailed: reason => {
            if (reason === FileViewError.FileNotFound) state.accept("");
            else state.loadError = "read";
        }
    }

    Component {
        id: writer
        FileView {
            id: output
            path: state.path
            preload: false
            atomicWrites: true
            printErrors: false
            onSaved: done(true)
            onSaveFailed: done(false)

            function done(ok) {
                Qt.callLater(state.finish, ok);
                output.destroy();
            }
        }
    }

    Process {
        id: prepare
        command: ["mkdir", "-p", "--", state.directory]
        onExited: (code, status) => {
            if (code === 0 && status === 0 && !state.loadError) {
                // A fresh writer also signals when restoring previously written text.
                const output = writer.createObject(root);
                output.setText(state.format(state.pending));
            } else {
                state.finish(false);
            }
        }
    }

    Process {
        id: discover
        command: ["/bin/sh", "-c", "exec locale -a"]
        running: true
        stdout: StdioCollector { id: installed }
        onExited: (code, status) => {
            state.discoveryError = code === 0 && status === 0 ? "" : "discover";
            if (state.discoveryError) return;
            state.locales = [...new Set(installed.text.split(/\r?\n/).filter(state.safeName))];
            state.discovered = true;
        }
    }
}
