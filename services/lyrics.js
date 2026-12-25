.pragma library

// Reads the lyrics of lrclib.net, and chooses among the versions of a song.

// A record -> [{ start, text, words: [{ start, text }] }], in seconds. words may be empty.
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

// Anyone can send lyrics in, so some are seconds late or early. Takes the first record,
// unless most of the other versions agree that its times are off: then the best of them.
function choose(records) {
    const versions = [], seen = {};
    for (const record of records) {
        const lines = parse(record);
        const times = lines.map(l => l.start.toFixed(1)).join();   // the same version often comes many times
        if (lines.length === 0 || seen[times]) continue;
        seen[times] = true;
        versions.push({ lines: lines, byWord: lines[0].words.length > 0, starts: starts(lines) });
    }
    if (versions.length === 0) return [];
    if (versions.length < 4) return versions[0].lines;

    for (const version of versions) {
        const gaps = versions.filter(v => v !== version).map(v => gap(version.starts, v.starts)).filter(g => g !== null);
        version.off = gaps.length >= 3 ? Math.abs(median(gaps)) : Infinity;
    }
    const first = versions[0];
    if (first.off === Infinity || first.off < 0.5) return first.lines;
    const best = versions.filter(v => v.off < 0.5);
    best.sort((a, b) => (b.byWord - a.byWord) || (a.off - b.off));
    return best.length > 0 ? best[0].lines : first.lines;
}

// When each line starts, by its first words. Repeated lines are left out.
function starts(lines) {
    const found = {};
    for (const line of lines) {
        const words = line.text.toLowerCase().replace(/[^\w\s]/g, "").trim().split(/\s+/).slice(0, 3).join(" ");
        if (words !== "") found[words] = words in found ? null : line.start;
    }
    return found;
}

// How much later a is than b, or null if they have too little in common.
function gap(a, b) {
    const gaps = Object.keys(a).filter(k => a[k] !== null && (b[k] ?? null) !== null).map(k => a[k] - b[k]);
    return gaps.length >= 5 ? median(gaps) : null;
}

function median(numbers) {
    const sorted = numbers.slice().sort((a, b) => a - b);
    return sorted[Math.floor(sorted.length / 2)];
}
