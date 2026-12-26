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
    const among = p => app.others.some(w => w.startsWith(p));
    if (text.length > 1 && parts.every(p => {
        if (app.name.includes(p) || among(p)) return true;
        const pieces = p.split(/[^a-z0-9+]+/).filter(w => w);   // "24-hour"
        return pieces.length > 1 && pieces.every(among);
    })) return 30;
    return 0;
}

// What sula itself does, by any of its names: `phrases` are prepared (plain). A little under an app that matches as well.
function scoreNames(phrases, text) {
    if (phrases.includes(text)) return 100;
    if (phrases.some(p => p.startsWith(text))) return text.length > 3 ? 85 : 62;
    if (phrases.some(p => p.includes(" " + text))) return 55;
    return 0;
}

// A setting among the apps: only the words it is known by, for a text long enough to mean them.
function scoreSetting(setting, text) {
    const points = score(setting, text);
    if (points === 70) return setting.initials === text ? 48 : 0;
    return points >= 50 ? Math.min(points - 22, text.length > 3 ? 100 : 45) : points === 30 && (text.length > 3 || setting.others.includes(text)) ? 18 : 0;
}

// Each opening counts as 1 and loses half of it every two weeks.
function weight(use, now) {
    return use ? use.count * Math.pow(0.5, (now - use.time) / (14 * 24 * 3600e3)) : 0;
}

// The first of an app's windows with the text in its title, or -1.
function titleAt(titles, text) {
    return text.length > 1 && titles ? titles.findIndex(title => title.includes(text)) : -1;
}

// A window's title without the app's name at its end: it is shown under the app.
function shortTitle(title, name) {
    const own = plain(name).split(" ")[0];
    const parts = /^(.+) [-—–|] (.+?)$/.exec(title ?? "");
    return parts && own && plain(parts[2]).includes(own) ? parts[1] : title ?? "";
}

// `titles`, of the open windows by the id of the app, find it too: after the names, before the other words.
function find(apps, text, used, now, titles) { return rank(apps, text, used, now, titles).map(m => m.app.entry); }
function rank(apps, text, used, now, titles) {   // with their points
    const wanted = plain(text.trim());
    return apps
        .map(app => {
            const use = weight(used[app.entry.id], now);
            const match = !wanted ? use : score(app, wanted) >= 50 || titleAt(titles?.[app.entry.id], wanted) < 0 ? score(app, wanted) : 45;
            return { app: app, points: match > 0 ? match + (wanted ? Math.min(20, 6 * Math.log2(1 + use)) : 0) : 0 };
        })
        .filter(m => m.points > 0)
        .sort((a, b) => b.points - a.points || a.app.name.localeCompare(b.app.name));
}

// Files, the best first: the name starts with the text, then the shortest path.
function sortFiles(paths, text) {
    const wanted = plain(text);
    return paths
        .map(path => ({ path: path, name: path.replace(/\/$/, "").split("/").pop() }))
        .map(f => Object.assign(f, { start: plain(f.name).startsWith(wanted) ? 0 : 1 }))
        .sort((a, b) => a.start - b.start || a.path.length - b.path.length);
}

// Of what has points, the `count` with the most.
function best(all, count) { return all.filter(m => m.points > 0).sort((a, b) => b.points - a.points).slice(0, count); }
