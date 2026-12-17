pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "search.js" as Find

// The wallpaper picker: finds the images and chooses one. It opens in the launcher's field, with a
// strip of its own under the bar (WallpaperStrip). The list is read only for an open or opening picker. The small
// images are made the first time they are seen, and kept in the cache.
Singleton {
    id: wallpapers

    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/kyma/wallpapers"
    readonly property bool open: Launch.open && Launch.mode === "wallpapers"

    property string query: ""
    readonly property string effectiveFolder: WallpaperFile.effectiveFolder
    readonly property string folder: effectiveFolder.startsWith(WallpaperFile.home + "/")
        ? "~" + effectiveFolder.slice(WallpaperFile.home.length) : effectiveFolder
    property var entries: []      // { path, name, key, words }
    property var results: []
    property int selected: 0
    readonly property var current: results[selected] ?? null
    property var small: ({})      // the keys with a small image
    // What the launcher's field also asks for
    readonly property string completion: ""
    readonly property int unfolded: -1
    function canUnfold() { return false; }

    // Opening

    property bool wanted: false
    function toggle() {
        if (open || wanted) {
            wanted = false;
            if (open) Launch.close();
            return;
        }
        wanted = true;   // once read, so that nothing shows up late
        list();
    }
    function forget() {
        if (open) return;
        clearList();
    }
    function clearList() {
        entries = [];
        results = [];
        small = {};
    }
    function list() {
        if ((!open && !wanted) || !WallpaperFile.folderReady || lister.running) return;
        lister.generation = folderGeneration;
        lister.command = ["sh", "-c", lister.script, "sh", effectiveFolder, cache];
        lister.running = true;
    }
    property int folderGeneration: 0
    onEffectiveFolderChanged: {
        ++folderGeneration;
        clearList();
        Qt.callLater(list);
    }
    Connections {
        target: WallpaperFile
        function onFolderReadyChanged() { Qt.callLater(wallpapers.list); }
    }
    Process {
        id: lister
        property int generation: 0
        readonly property string script: `
            folder=$1
            mkdir -p "$2"
            ls "$2"
            echo /
            find -L "$folder" -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -printf '%T@ %p\\n' 2>/dev/null
        `
        stdout: StdioCollector { id: listed }
        onExited: {
            if (generation !== wallpapers.folderGeneration) {
                Qt.callLater(wallpapers.list);
                return;
            }
            if (!wallpapers.wanted && !wallpapers.open) return;
            wallpapers.read(listed.text);
            if (wallpapers.wanted) {
                wallpapers.wanted = false;
                Launch.show("wallpapers");
            }
        }
    }
    function read(text) {
        const lines = text.split("\n");
        const split = lines.indexOf("/");
        const made = new Set(lines.slice(0, split).filter(name => /^[a-f0-9]{32}\.jpg$/.test(name))
            .map(name => name.slice(0, -4)));
        const found = [];
        for (const line of lines.slice(split + 1)) {
            const parts = line.match(/^([\d.]+) (.*)$/);
            if (!parts) continue;
            const name = parts[2].replace(/^.*\//, "").replace(/\.\w+$/, "");
            found.push({ path: parts[2], name: name, key: String(Qt.md5(line)), words: Find.plain(name) });
        }
        found.sort((a, b) => a.name.localeCompare(b.name) || (a.path < b.path ? -1 : 1));
        const kept = {};
        for (const entry of found) if (made.has(entry.key)) kept[entry.key] = true;
        const old = [...made].filter(key => !kept[key]);   // of images that are gone or changed
        if (found.length > 0 && old.length > 0) Quickshell.execDetached(["rm", "-f", "--", ...old.map(smallPath)]);
        small = kept;
        const filter = open ? query : "";
        query = "";
        entries = found;
        results = found;
        selected = Math.max(0, found.findIndex(e => e.path === WallpaperFile.path));
        if (filter) type(filter);
    }
    function smallPath(key) { return cache + "/" + key + ".jpg"; }

    // Searching

    function type(text) {
        if (text === query) return;
        const was = current;
        query = text;
        const parts = Find.plain(query).split(/\s+/).filter(p => p);
        const found = entries.filter(e => parts.every(p => e.words.includes(p)));
        selected = Math.max(0, found.indexOf(was));   // first, so that it never points past the end
        results = found;
    }
    function move(step) { selected = Math.max(0, Math.min(results.length - 1, selected + step)); }

    // Choosing

    function choose() {
        if (!current) return;
        Cove.tap();
        WallpaperFile.set(current.path);
        draw();
        const image = small[current.key] ? smallPath(current.key) : current.path;
        if (WallpaperFile.colors) {
            recolor.image = image;
            recolor.restart();
        }
        login.image = image;
        login.restart();
        Launch.close();
    }

    // The colours of other programs, through matugen and the templates the user gave it: without
    // either, nothing happens. Once, when no other was chosen for a moment, and from the small
    // image, which gives almost the same colours with far less work.
    Timer {
        id: recolor
        property string image: ""
        interval: 1500
        onTriggered: Quickshell.execDetached(["sh", "-c", `
            command -v matugen >/dev/null && [ -f "\${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml" ] || exit 0
            exec nice -n 15 matugen image "$1" -m dark -t scheme-tonal-spot --source-color-index 0 --quiet
        `, "sh", image])
    }

    // The login screen's copy (sddm/), where the greeter can read it: only if root made this person's
    // folder for them (/var/lib/kyma/<user>, theirs alone; one per person, so the login shows each
    // one's own). Small, blurred and darkened here, once (about 0.1 s), so the greeter only shows it.
    Timer {
        id: login
        property string image: ""
        interval: 1500
        onTriggered: Quickshell.execDetached(["sh", "-c", `
            dir="/var/lib/kyma/$(id -un)"
            [ -d "$dir" ] && [ -O "$dir" ] && [ -w "$dir" ] || exit 0
            nice -n 15 magick "$1" -resize 480x -blur 0x6 -modulate 55,112 -quality 85 "$dir/.login-wallpaper.jpg" &&
                mv -f "$dir/.login-wallpaper.jpg" "$dir/login-wallpaper.jpg"
        `, "sh", image])
    }

    // The process that draws it. With one already there, this does nothing: the real path, so that
    // a symlink to the config does not count as another one. MALLOC_CONF: Quickshell's jemalloc gives
    // back what is freed at once, instead of keeping it in a process that then sits idle for hours
    // (measured: 20 to 30 MB per image read). no-hugepages: see the script.
    function draw() {
        if (WallpaperFile.path === "") return;
        Quickshell.execDetached(["sh", "-c", `MALLOC_CONF=narenas:1,tcache:false,dirty_decay_ms:0,muzzy_decay_ms:0 exec "$2" "$(command -v qs || command -v quickshell)" --no-duplicate --daemonize --path "$(readlink -f "$1")"`,
            "sh", Quickshell.shellDir + "/wallpaper.qml", Quickshell.shellDir + "/scripts/no-hugepages"]);
    }
    Component.onCompleted: draw()
}
