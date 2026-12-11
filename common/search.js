.pragma library

// How well the apps match what was typed, and how much they are used.

function plain(text) {   // lower case, no accents
    return (text ?? "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
}

// What is compared with the text, worked out once.
function prepare(entry) {
    const name = plain(entry.name);
    const words = name.split(/[^a-z0-9+]+/).filter(w => w);
    const others = plain([entry.genericName, ...(entry.keywords ?? []), entry.id].join(" "));
    return {
        entry: entry, name: name, words: words, initials: words.map(w => w[0]).join(""),
        others: others.split(/[^a-z0-9+]+/).filter(w => w)
    };
}

function score(app, text) {
    if (app.name === text) return 110;
    if (app.name.startsWith(text)) return 100;
    if (app.name.includes(" " + text) || app.words.some(w => w.startsWith(text))) return 80;
    if (text.length > 1 && app.initials.startsWith(text)) return 70;
    if (text.length > 1 && app.name.includes(text)) return 50;
    const parts = text.split(" ").filter(p => p);
    if (text.length > 1 && parts.every(p => app.name.includes(p) || app.others.some(w => w.startsWith(p)))) return 30;
    return 0;
}

// Each opening counts as 1 and loses half of it every two weeks.
function weight(use, now) {
    return use ? use.count * Math.pow(0.5, (now - use.time) / (14 * 24 * 3600e3)) : 0;
}

function find(apps, text, used, now) {
    const wanted = plain(text.trim());
    return apps
        .map(app => {
            const use = weight(used[app.entry.id], now);
            const match = wanted ? score(app, wanted) : use;
            return { app: app, points: match > 0 ? match + (wanted ? Math.min(20, 6 * Math.log2(1 + use)) : 0) : 0 };
        })
        .filter(m => m.points > 0)
        .sort((a, b) => b.points - a.points || a.app.name.localeCompare(b.app.name))
        .map(m => m.app.entry);
}

// Files, the best first: the name starts with the text, then the shortest path.
function sortFiles(paths, text) {
    const wanted = plain(text);
    return paths
        .map(path => ({ path: path, name: path.replace(/\/$/, "").split("/").pop() }))
        .map(f => Object.assign(f, { start: plain(f.name).startsWith(wanted) ? 0 : 1 }))
        .sort((a, b) => a.start - b.start || a.path.length - b.path.length);
}
