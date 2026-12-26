pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Which image is the wallpaper, and the options about it: what sula and the process that draws it
// (wallpaper.qml) share. Both files are watched, so a change in one shows in the other.
Singleton {
    id: wallpaper

    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/sula"
    readonly property string path: chosen.text().replace(/\n$/, "")
    readonly property string selectionFile: state + "/wallpaper"
    signal selectionSaved()
    function set(path) { chosen.setText(path + "\n"); }

    // Keep the last choice in the legacy file for the lock and global hooks.
    // Only the renderer and picker need to resolve a connector to a stable ID.
    readonly property bool perDisplay: saved.document.perDisplay === true
    readonly property bool displayBusy: saved.saving
    readonly property string displayError: saved.error
    readonly property string selectionError: chosen.failure
    readonly property var assignments: {
        const paths = saved.document.displayPaths;
        return perDisplay && paths && typeof paths === "object" && !Array.isArray(paths) ? paths : {};
    }

    function setPerDisplay(enabled) {
        if (typeof enabled !== "boolean" || displayBusy) return false;
        return saved.save(enabled ? { perDisplay: true } : { perDisplay: undefined, displayPaths: undefined });
    }

    function outputFor(connector) {
        if (!Displays.screenFor(connector)) return null;
        return Displays.outputs.find(output => output.enabled && output.connector === connector) ?? null;
    }

    function validPath(value) {
        return typeof value === "string" && value.startsWith("/") && !/[\0\r\n]/.test(value);
    }

    function assign(connector, image) {
        if (!perDisplay || displayBusy || !validPath(image) || !Displays.ready || Displays.busy || Displays.error)
            return false;
        const target = outputFor(connector);
        if (!target) return false;
        const paths = Object.assign(Object.create(null), assignments);
        // Pin other screens before the shared fallback moves to the new choice.
        for (const output of Displays.outputs) {
            if (output.enabled && !validPath(paths[output.id]) && validPath(path))
                paths[output.id] = path;
        }
        paths[target.id] = image;
        return saved.save({ displayPaths: paths });
    }

    function pathFor(connector) {
        if (!perDisplay) return path;
        const output = outputFor(connector);
        const image = output && assignments[output.id];
        if (!validPath(image)) return path;
        for (let i = 0; i < watches.count; ++i) {
            const watch = watches.objectAt(i);
            if (watch?.path === image && watch.available) return image;
        }
        return path;
    }

    // Watch metadata only. Never read a full image into the settings process.
    Instantiator {
        id: watches
        model: wallpaper.perDisplay ? [...new Set(Displays.outputs.filter(o => o.enabled)
            .map(o => wallpaper.assignments[o.id]).filter(value => wallpaper.validPath(value)))] : []
        delegate: FileView {
            id: watch
            required property string modelData
            property bool available: false
            path: modelData
            preload: false
            watchChanges: true
            printErrors: false
            onFileChanged: probe.check()
            readonly property Process probe: Process {
                id: probe
                property bool again: false
                command: ["sh", "-c", '[ -f "$1" ] && [ -r "$1" ]', "sh", watch.path]
                function check() {
                    if (running) again = true;
                    else running = true;
                }
                onExited: code => {
                    watch.available = code === 0;
                    if (again) {
                        again = false;
                        Qt.callLater(check);
                    }
                }
            }
            Component.onCompleted: probe.check()
        }
    }

    // The options, in ~/.config/sula/wallpaper.json
    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: typeof saved.document.folder === "string" ? saved.document.folder : ""
    readonly property string effectiveFolder: expandFolder(folder) || defaults.folder
    readonly property bool folderReady: saved.ready && effectiveFolder !== ""
    readonly property bool folderBusy: validator.running || saved.saving
    readonly property string folderError: saved.error || validator.failure
    property alias transition: options.transition   // "fade" or "none"
    property alias colors: options.colors           // whether the colours of the programs follow it
    readonly property string rotation: !saved.loadError && ["hourly", "daily"].includes(saved.document.rotation)
        ? saved.document.rotation : "never"
    readonly property string rotationError: saved.error

    function setRotation(mode) {
        return ["never", "hourly", "daily"].includes(mode) && saved.save({ rotation: mode });
    }

    function expandFolder(value) {
        if (typeof value !== "string" || /[\0\r\n]/.test(value)) return "";
        if (value === "~") return home;
        if (value.startsWith("~/")) return home + value.slice(1);
        return value.startsWith("/") ? value : "";
    }

    function setFolder(value) {
        if (!saved.ready || saved.loadError || folderBusy) return false;
        const path = expandFolder(value);
        if (!path) {
            validator.failure = "invalid-folder";
            return false;
        }
        validator.failure = "";
        validator.value = value;
        validator.command = ["sh", "-c", '[ -d "$1" ] && [ -r "$1" ] && [ -x "$1" ]', "sh", path];
        validator.running = true;
        return true;
    }

    function resetFolder() {
        if (folderBusy || !saved.save({ folder: undefined })) return false;
        validator.failure = "";
        return true;
    }

    Process {
        id: defaults
        property string folder: ""
        running: true
        command: ["sh", "-c", "xdg-user-dir PICTURES 2>/dev/null"]
        stdout: StdioCollector { id: pictures }
        onExited: code => {
            const path = code === 0 ? wallpaper.expandFolder(pictures.text.replace(/\n$/, "")) : "";
            folder = (path || wallpaper.home + "/Pictures").replace(/\/+$/, "") + "/Wallpapers";
        }
    }

    Process {
        id: validator
        property string value: ""
        property string failure: ""
        onExited: code => {
            if (code !== 0) failure = "unavailable-folder";
            else saved.save({ folder: value });
        }
    }

    FileView {
        id: chosen
        path: wallpaper.selectionFile
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        property string failure: ""
        onSaveFailed: failure = "write"
        onSaved: {
            failure = "";
            wallpaper.selectionSaved();
        }
    }
    function setOption(name, value) {
        if (name === "rotation") return setRotation(value);
        if (name === "folder") return value === "" ? resetFolder() : setFolder(value);
        if (name !== "transition" && name !== "colors") return false;
        if (!saved.save({ [name]: value })) return false;
        options[name] = value;
        return true;
    }

    ChoicesFile {
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/wallpaper.json"
        JsonAdapter {
            id: options
            property string folder: ""
            property string transition: "fade"
            property bool colors: true
        }
    }
}
