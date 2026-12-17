pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which image is the wallpaper, and the options about it: what kyma and the process that draws it
// (wallpaper.qml) share. Both files are watched, so a change in one shows in the other.
Singleton {
    id: wallpaper

    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/kyma"
    readonly property string path: chosen.text().replace(/\n$/, "")
    readonly property string selectionFile: state + "/wallpaper"
    signal selectionSaved()
    function set(path) { chosen.setText(path + "\n"); }

    // The options, in ~/.config/kyma/wallpaper.json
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
        onSaved: wallpaper.selectionSaved()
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
        path: Quickshell.env("HOME") + "/.config/kyma/wallpaper.json"
        JsonAdapter {
            id: options
            property string folder: ""
            property string transition: "fade"
            property bool colors: true
        }
    }
}
