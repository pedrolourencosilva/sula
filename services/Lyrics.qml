pragma Singleton
import QtQuick
import Quickshell
import "lyrics.js" as Reader

// Synced lyrics from lrclib.net, for one track at a time.
// Only the artist, title, album and length of the track are sent.
Singleton {
    id: lyrics

    property bool shown: false   // whether the media menu is showing them

    property string state: "idle"   // idle, loading, ready, none
    // [{ start, text, words: [{ start, text }] }], in seconds. words may be empty.
    property var lines: []

    property string key: ""        // the track the lines belong to
    // Keep recent tracks available when the menu reopens, without retaining every track
    // played while the shell has been running.
    readonly property int cachedTracks: 16
    readonly property var cache: new Map()

    function load(artist, title, album, seconds) {
        const wanted = title === "" ? "" : artist + "\n" + title;
        if (wanted === key) return;
        key = wanted;
        lines = [];
        if (key === "") { state = "idle"; return; }
        if (cache.has(key)) { finish(key, cache.get(key)); return; }

        state = "loading";
        const exact = { artist_name: artist, track_name: title, album_name: album };
        if (seconds > 0) exact.duration = Math.round(seconds);
        request("get", exact, wanted, found => {
            const given = Reader.parse(found);
            if (given.length > 0) finish(wanted, given);
            // Search by a cleaner title for other versions of the same length: one may be
            // better timed, or the only one.
            const plain = title.replace(/\s*[(\[](feat|ft|with)\b.*$/i, "")
                               .replace(/\s+-\s+.*(remaster|version|edit|live|mono|stereo).*$/i, "");
            request("search", { artist_name: artist, track_name: plain }, wanted, results => {
                const near = (Array.isArray(results) ? results : []).filter(r =>
                    r.syncedLyrics && (seconds <= 0 || Math.abs(r.duration - seconds) <= 2));
                const best = Reader.choose([found, ...near]);
                if (JSON.stringify(best) !== JSON.stringify(given)) finish(wanted, best);
                else if (given.length === 0) finish(wanted, []);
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
        xhr.setRequestHeader("Lrclib-Client", "Sula (https://github.com/pedrolourencosilva/sula)");   // they ask apps to say who they are
        xhr.send();
    }

    function finish(wanted, parsed) {
        if (wanted !== key) return;
        if (parsed.length > 0) {
            cache.delete(wanted);
            cache.set(wanted, parsed);
            if (cache.size > cachedTracks) cache.delete(cache.keys().next().value);
        }
        lines = parsed;
        state = parsed.length > 0 ? "ready" : "none";
    }
}
