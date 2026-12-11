pragma Singleton
import QtQuick
import Quickshell

// Synced lyrics from lrclib.net, for one track at a time.
// Only the artist, title, album and length of the track are sent.
Singleton {
    id: lyrics

    property bool shown: false   // whether the media menu is showing them

    property string state: "idle"   // idle, loading, ready, none
    // [{ start, text, words: [{ start, text }] }], in seconds. words may be empty.
    property var lines: []

    property string key: ""        // the track the lines belong to
    property var cache: ({})       // { key: lines }

    function load(artist, title, album, seconds) {
        const wanted = title === "" ? "" : artist + "\n" + title;
        if (wanted === key) return;
        key = wanted;
        lines = [];
        if (key === "") { state = "idle"; return; }
        if (cache[key]) { finish(key, cache[key]); return; }

        state = "loading";
        const exact = { artist_name: artist, track_name: title, album_name: album };
        if (seconds > 0) exact.duration = Math.round(seconds);
        request("get", exact, wanted, found => {
            const parsed = parse(found);
            if (parsed.length > 0) { finish(wanted, parsed); return; }
            // Not found: search by a cleaner title, and accept only the same length.
            const plain = title.replace(/\s*[(\[](feat|ft|with)\b.*$/i, "")
                               .replace(/\s+-\s+.*(remaster|version|edit|live|mono|stereo).*$/i, "");
            request("search", { artist_name: artist, track_name: plain }, wanted, results => {
                const match = (Array.isArray(results) ? results : []).find(r =>
                    r.syncedLyrics && (seconds <= 0 || Math.abs(r.duration - seconds) <= 3));
                finish(wanted, parse(match));
            });
        });
    }

    function request(path, params, wanted, done) {
        const query = Object.keys(params).filter(k => params[k])
            .map(k => k + "=" + encodeURIComponent(params[k])).join("&");
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || wanted !== lyrics.key) return;
            let result = null;
            if (xhr.status === 200) {
                try { result = JSON.parse(xhr.responseText); } catch (e) {}
            }
            done(result);
        };
        xhr.open("GET", "https://lrclib.net/api/" + path + "?" + query);
        xhr.send();
    }

    function finish(wanted, parsed) {
        if (wanted !== key) return;
        if (parsed.length > 0) cache[wanted] = parsed;
        lines = parsed;
        state = parsed.length > 0 ? "ready" : "none";
    }

    function parse(record) {
        if (!record) return [];
        const byWord = record.lyricsfile ? parseWords(record.lyricsfile) : [];
        return byWord.length > 0 ? byWord : parseLrc(record.syncedLyrics ?? "");
    }

    // "[01:23.45] text", one per line
    function parseLrc(text) {
        const found = [];
        for (const row of text.split("\n")) {
            const m = row.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/);
            if (m) found.push({ start: Number(m[1]) * 60 + Number(m[2]), text: m[3], words: [] });
        }
        return found;
    }

    // LRCLIB's word-by-word format: a small, regular subset of YAML.
    function parseWords(text) {
        const found = [];
        let inLines = false, line = null, word = null;
        for (const row of text.split("\n")) {
            if (/^\S/.test(row) && !row.startsWith("- ")) { inLines = row.trim() === "lines:"; continue; }
            if (!inLines) continue;
            let m;
            if ((m = row.match(/^- text: ?(.*)$/))) {
                line = { start: 0, text: unquote(m[1]), words: [] };
                word = null;
                found.push(line);
            } else if (line && (m = row.match(/^  - text: ?(.*)$/))) {
                word = { start: 0, text: unquote(m[1]) };
                line.words.push(word);
            } else if (line && (m = row.match(/^ +start_ms: (\d+)/))) {
                (word ?? line).start = Number(m[1]) / 1000;
            }
        }
        // Any line without words would show incomplete: use the plain format instead.
        if (found.some(l => l.words.length === 0)) return [];
        for (const l of found) l.text = l.words.map(w => w.text).join("").trim();
        return found;
    }

    function unquote(value) {
        if (/^'.*'$/.test(value)) return value.slice(1, -1).replace(/''/g, "'");
        if (/^".*"$/.test(value)) { try { return JSON.parse(value); } catch (e) {} }
        return value;
    }
}
