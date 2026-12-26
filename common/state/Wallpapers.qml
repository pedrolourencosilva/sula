pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common.options
import qs.services
import "search.js" as Find

// The wallpaper picker: finds the images and chooses one. It opens in the launcher's field, with a
// strip of its own under the bar (WallpaperStrip). The list is read only for an open or opening picker. The small
// images are made the first time they are seen, and kept in the cache.
Singleton {
    id: wallpapers

    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/sula/wallpapers"
    readonly property bool open: Launch.open && Launch.mode === "wallpapers"

    // The themes of other programs: sula's own (system/apps/sync), then the person's provider, if there is one
    readonly property alias themes: appThemes
    ChoicesFile {
        id: appThemes
        path: Quickshell.env("HOME") + "/.config/sula/app-themes.json"
    }
    readonly property string themeRequest: {
        if (!Options.ready || Options.saving || Options.error || !appThemes.ready || appThemes.saving || appThemes.error)
            return "";
        const apps = appThemes.document;
        if (!Object.keys(apps).length) return "";
        const theme = ["dark", "light", "wallpaper"].includes(apps.theme) ? apps.theme : Options.materialOptic;   // a theme of their own does not follow the Material
        return JSON.stringify([apps, theme, theme === "dark" ? "" : WallpaperFile.path]);
    }
    onThemeRequestChanged: if (themeRequest) syncThemes.restart()
    Timer {
        id: syncThemes
        interval: 250
        onTriggered: {
            if (!wallpapers.themeRequest) return;
            if (provider.running) provider.again = true;
            else provider.running = true;
        }
    }
    Process {
        id: provider
        property bool again: false
        command: ["sh", "-c", `
            python3 "$0"; failed=$?
            own="$HOME/.config/sula/app-theme"
            if [ -x "$own" ]; then "$own" || failed=$?; fi
            exit $failed
        `, Quickshell.shellPath("system/apps/sync")]
        onExited: code => {
            if (code !== 0) console.warn("Application theme sync failed", code);
            if (again) {
                again = false;
                syncThemes.restart();
            }
        }
    }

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
        rotation.reset();
    }
    Connections {
        target: WallpaperFile
        function onFolderReadyChanged() {
            Qt.callLater(wallpapers.list);
            rotation.reset();
        }
        function onPathChanged() {
            if (!wallpapers.drawn) wallpapers.draw();   // the first one
            rotation.reset();
        }
        function onSelectionSaved() { rotation.reset(); }
    }
    Process {
        id: lister
        property int generation: 0
        readonly property string script: `
            folder=$1
            mkdir -p "$2"
            ls "$2"
            echo /
            ${wallpapers.findImages}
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
    // Sula's own only while the person has none, in the folder nobody has chosen
    readonly property string findImages: (WallpaperFile.folder === "" ? `[ -n "$(find -L "$folder" -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -print -quit 2>/dev/null)" ] || folder='${Quickshell.shellPath("assets/wallpapers").replace(/'/g, "'\\''")}'
        ` : "") + `find -L "$folder" -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -printf '%T@ %p\\0' 2>/dev/null`

    function images(text) {
        const found = [];
        for (const line of text.split("\0")) {
            const parts = line.match(/^([\d.]+) (.*)$/);
            if (!parts || /[\r\n]/.test(line)) continue;
            const name = parts[2].replace(/^.*\//, "").replace(/\.\w+$/, "");
            found.push({ path: parts[2], name: name, key: String(Qt.md5(line)), words: Find.plain(name) });
        }
        return found.sort((a, b) => a.name.localeCompare(b.name) || (a.path < b.path ? -1 : a.path > b.path ? 1 : 0));
    }
    function read(text) {
        const split = text.indexOf("\n/\n");
        const start = text.startsWith("/\n") ? 2 : split < 0 ? text.length : split + 3;
        const made = new Set(text.slice(0, start).split("\n").filter(name => /^[a-f0-9]{32}\.jpg$/.test(name))
            .map(name => name.slice(0, -4)));
        const found = images(text.slice(start));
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

    // Rotation runs independently of the picker and never opens it or cleans its cache.
    readonly property double rotationInterval: WallpaperFile.rotation === "hourly" ? 3600000
        : WallpaperFile.rotation === "daily" ? 86400000 : 0
    onRotationIntervalChanged: rotation.reset()

    Timer {
        id: rotation
        property int generation: 0
        property double fallbackAnchor: 0
        property double retryAt: 0

        function reset() {
            retryAt = 0;
            reschedule();
        }
        function reschedule() {
            ++generation;
            stop();
            if (wallpapers.rotationInterval && WallpaperFile.folderReady) Qt.callLater(probe);
        }
        function probe() {
            if (!wallpapers.rotationInterval || !WallpaperFile.folderReady || modified.running || candidates.running) return;
            modified.generation = generation;
            modified.running = true;
        }
        function arm(anchor) {
            const now = Date.now();
            const due = Math.max(anchor + wallpapers.rotationInterval, retryAt);
            interval = Math.max(1, due - now);
            restart();
        }
        onTriggered: {
            candidates.generation = generation;
            candidates.command = ["sh", "-c", 'folder=$1; ' + wallpapers.findImages, "sh", wallpapers.effectiveFolder];
            candidates.running = true;
        }
    }

    Process {
        id: modified
        property int generation: 0
        command: ["stat", "-c", "%Y", "--", WallpaperFile.selectionFile]
        stdout: StdioCollector { id: timestamp }
        onExited: code => {
            if (generation !== rotation.generation) {
                Qt.callLater(rotation.probe);
                return;
            }
            const now = Date.now();
            if (!rotation.fallbackAnchor) rotation.fallbackAnchor = now;
            const mtime = code === 0 ? Number(timestamp.text.trim()) * 1000 : NaN;
            rotation.arm(Number.isFinite(mtime) ? Math.min(mtime, now) : rotation.fallbackAnchor);
        }
    }

    Process {
        id: candidates
        property int generation: 0
        stdout: StdioCollector { id: candidatesOutput }
        onExited: code => {
            if (generation !== rotation.generation) {
                Qt.callLater(rotation.probe);
                return;
            }
            const found = code === 0 ? wallpapers.images(candidatesOutput.text) : [];
            const previous = found.findIndex(entry => entry.path === WallpaperFile.path);
            const next = found.length ? found[(previous + 1) % found.length] : null;
            const now = Date.now();
            rotation.retryAt = now + wallpapers.rotationInterval;
            if (next && next.path !== WallpaperFile.path) wallpapers.apply(next);
            rotation.arm(now);
        }
    }

    // Qt's timer can pause during suspend. Re-read the deadline after logind reports resume.
    Process {
        running: wallpapers.rotationInterval > 0
        command: ["sh", "-c", "w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "   // ends with a killed shell
            + "exec $w gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: line => {
                if (line.endsWith("org.freedesktop.login1.Manager.PrepareForSleep (false,)"))
                    rotation.reschedule();
            }
        }
    }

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

    property var pendingChoice: null
    Connections {
        target: WallpaperFile
        function onDisplayBusyChanged() {
            if (WallpaperFile.displayBusy || !wallpapers.pendingChoice) return;
            const entry = wallpapers.pendingChoice;
            wallpapers.pendingChoice = null;
            if (!WallpaperFile.displayError) wallpapers.apply(entry);
        }
    }

    // With no images, a folder is asked for, and the picker comes back with what is in it
    readonly property bool bare: entries.length === 0 && !lister.running && WallpaperFile.folderReady
    function chooseFolder() {
        if (FolderChooser.busy || WallpaperFile.folderBusy) return;
        Cove.tap();
        Launch.close();
        FolderChooser.choose("Choose a wallpaper folder", effectiveFolder, path => { WallpaperFile.setFolder(path); if (!Launch.open) toggle(); });
    }
    function choose(connector = "") {
        if (open && bare) { chooseFolder(); return false; }
        if (!current) return false;
        if (WallpaperFile.perDisplay) {
            if (!WallpaperFile.assign(connector, current.path)) return false;
            pendingChoice = current;
        } else {
            apply(current);
        }
        Cove.tap();
        Launch.close();
        return true;
    }

    function apply(entry) {
        WallpaperFile.set(entry.path);
        draw();
        const image = small[entry.key] ? smallPath(entry.key) : entry.path;
        if (WallpaperFile.colors) {
            recolor.image = image;
            recolor.restart();
        }
        login.image = image;
        login.missing = false;
        login.restart();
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

    // The login screen's copy (system/sddm/), where the greeter can read it: only if root made this person's
    // folder for them (/var/lib/sula/<user>, theirs alone; one per person, so the login shows each
    // one's own). Small, blurred and darkened here, once (about 0.1 s), so the greeter only shows it.
    Timer {
        id: login
        property string image: ""
        property bool missing: false   // only if there is none: the first one, or a login screen set up after it
        interval: 1500
        onTriggered: Quickshell.execDetached(["sh", "-c", `
            dir="/var/lib/sula/$(id -un)"
            [ -d "$dir" ] && [ -O "$dir" ] && [ -w "$dir" ] || exit 0
            [ "$3" = true ] && [ -e "$dir/login-wallpaper.jpg" ] && exit 0
            dim=$("$2" "$1" | tr -d .)   # 0.55, or less for a very light one
            nice -n 15 magick "$1" -resize 480x -blur 0x6 -modulate "$((10#\${dim:-055})),112" -quality 85 "$dir/.login-wallpaper.jpg" &&
                mv -f "$dir/.login-wallpaper.jpg" "$dir/login-wallpaper.jpg"
        `, "sh", image, Quickshell.shellDir + "/scripts/wallpaper-dim", missing])
    }

    // The process that draws it. With one already there, this does nothing: the real path, so that
    // a symlink to the config does not count as another one. MALLOC_CONF: Quickshell's jemalloc gives
    // back what is freed at once, instead of keeping it in a process that then sits idle for hours
    // (measured: 20 to 30 MB per image read). no-hugepages: see the script.
    property bool drawn: false
    function draw() {
        if (WallpaperFile.path === "") return;
        drawn = true;
        login.image = WallpaperFile.path;
        login.missing = true;
        login.restart();
        Quickshell.execDetached(["sh", "-c", `unset QS_DISABLE_CRASH_HANDLER; MALLOC_CONF=narenas:1,tcache:false,dirty_decay_ms:0,muzzy_decay_ms:0 exec "$2" "$(command -v qs || command -v quickshell)" --no-duplicate --daemonize --path "$(readlink -f "$1")"`,
            "sh", Quickshell.shellDir + "/wallpaper.qml", Quickshell.shellDir + "/scripts/no-hugepages"]);
    }
    Component.onCompleted: {
        draw();
        rotation.reschedule();
    }
}
