pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The words that find units and emoji (assets/names/, written by scripts/unicode-names), in English and in the language
// of the system. Read from the disk only when asked for.
Singleton {
    id: names

    // As the files are called. The language of the text and the one of the formats may be two.
    readonly property var languages: {
        const own = [...(Qt.locale().uiLanguages ?? []).slice(0, 1), Qt.locale().name]
            .map(name => name.split(/[-_.]/)[0].toLowerCase()).map(name => name === "nb" || name === "nn" ? "no" : name);
        return [...new Set(["en", ...own])].filter(name => /^[a-z]{2,3}$/.test(name) && name !== "c");
    }
    function read(file) {   // "" where there is none: a language with no names
        disk.path = Quickshell.shellPath("assets/names/" + file);
        const text = disk.text();
        disk.path = "";
        return text;
    }
    function parse(file) {
        try { return JSON.parse(read(file)); } catch (e) { return null; }
    }
    FileView { id: disk; blockLoading: true; printErrors: false }
}
