pragma Singleton
import Quickshell

// What an app is called in the bar, the dock and the apps list: the name of its desktop entry,
// or a shorter one chosen here. Found from a window's appId, the id of a desktop entry or the name
// of a program.
Singleton {
    id: names

    readonly property string own: "org.quickshell"   // kyma's only window: the settings
    readonly property string settingsName: "Kyma Settings"

    // Shorter names, by the id of the desktop entry or, for apps without one, the appId.
    readonly property var short: ({
        "zen": "Zen",
        "kitty": "Kitty",
        "brave-origin": "Brave",
        "com.heroicgameslauncher.hgl": "Heroic",
        "com.microsoft.VSCode": "VS Code",
        "ski": "Files",
        [own]: settingsName
    })

    // Desktop entries by the program they run: "code" for "code %F", "zen" for ".../zen-bin %u".
    // Launchers that run something else tell nothing.
    readonly property var byProgram: {
        const found = {};
        for (const entry of DesktopEntries.applications.values) {
            const program = names.program(entry.command?.[0] ?? "");
            if (program && !/^(env|sh|bash|flatpak|snap|gtk-launch|xdg-open|wine|steam)$/.test(program) && !found[program])
                found[program] = entry;
        }
        return found;
    }
    function program(path) { return path.replace(/.*\//, "").replace(/-bin$/, ""); }

    // "ski-trash" also belongs to "ski".
    function entryOf(id) {
        if (!id) return null;
        const entry = DesktopEntries.heuristicLookup(id);
        if (entry) return entry;
        const parts = id.split("-");
        while (parts.pop() && parts.length > 0) {
            const shorter = DesktopEntries.byId(parts.join("-"));
            if (shorter) return shorter;
        }
        return null;
    }
    function shortOf(id) {
        const parts = id.split("-");
        while (parts.length > 0) {
            const found = short[parts.join("-")];
            if (found) return found;
            parts.pop();
        }
        return null;
    }

    // `id` is an appId or the id of a desktop entry; `program`, a process's name, for when there
    // is no window to tell.
    function of(id, program) {
        const entry = entryOf(id) ?? byProgram[program || id || ""] ?? entryOf(program);
        const name = (entry ? short[entry.id] ?? entry.name : null)
            ?? (id ? shortOf(id) ?? id.replace(/^[a-z]+\.[^.]+\./, "") : program ?? "");   // com.stremio.Stremio: Stremio
        return name.charAt(0).toUpperCase() + name.slice(1);
    }
}
