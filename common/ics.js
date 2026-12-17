.pragma library

// Reads calendars in the iCalendar format. Times with a time zone are taken as local.

// Keep legacy webcal and webcals lines readable. Reject whitespace and controls
// before passing a submitted address to the network worker.
function address(value) {
    if (typeof value !== "string") return "";
    const text = value.trim().replace(/^webcals?:/i, "https:")
        .replace(/^https?:/i, scheme => scheme.toLowerCase());
    return /^https?:\/\/[^/?#\s\\]+[^\s\\]*$/.test(text) && !/[\x00-\x1f\x7f]/.test(text)
        ? text : "";
}

function rows(text) {
    return text.replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n").replace(/\n[ \t]/g, "").split("\n");
}

function readCalendar(text) {
    const stack = [];
    let started = false, calendarName = "";
    for (const row of rows(text)) {
        if (!row.trim()) continue;
        const part = row.match(/^([A-Za-z0-9-]+)((?:;(?:"[^"]*"|[^":])*)?):(.*)$/);
        if (!part) return null;
        const key = part[1].toUpperCase(), value = part[3];
        if (key === "BEGIN") {
            if (!stack.length && (started || value !== "VCALENDAR")) return null;
            started = true;
            stack.push(value);
        } else if (key === "END") {
            if (!stack.length || stack.pop() !== value) return null;
        } else {
            if (!stack.length) return null;
            if (stack.length === 1 && (key === "X-WR-CALNAME" || (key === "NAME" && !calendarName)))
                calendarName = value.replace(/\\n/gi, " ").replace(/\\(.)/g, "$1");
        }
    }
    return started && !stack.length ? { name: calendarName, events: parse(text) } : null;
}

// Text -> [{ uid, title, start, end, allDay, rule, skipped, replaces }]
function parse(text) {
    const events = [];
    let event = null, nested = 0;
    for (const row of rows(text)) {
        const m = row.match(/^([A-Za-z-]+)((?:;(?:"[^"]*"|[^":])*)?):(.*)$/);
        if (!m) continue;
        const name = m[1].toUpperCase(), value = m[3];
        if (name === "BEGIN" && value === "VEVENT") { event = { skipped: [], rule: null }; nested = 0; continue; }
        if (!event) continue;
        if (name === "BEGIN") { nested++; continue; }   // alarms inside the event
        if (name === "END" && value !== "VEVENT") { nested--; continue; }
        if (nested > 0) continue;

        if (name === "END") {
            if (event.start) {
                if (!event.end) event.end = event.allDay ? addDays(event.start, 1) : event.start;
                events.push(event);
            }
            event = null;
        } else if (name === "UID") event.uid = value;
        else if (name === "SUMMARY") event.title = value.replace(/\\n/gi, " ").replace(/\\(.)/g, "$1");
        else if (name === "STATUS") event.cancelled = value === "CANCELLED";
        else if (name === "DTSTART") { event.start = date(value); event.allDay = !value.includes("T"); }
        else if (name === "DTEND") event.end = date(value);
        else if (name === "RRULE") event.rule = rule(value);
        else if (name === "EXDATE") for (const v of value.split(",")) event.skipped.push(date(v)?.getTime());
        else if (name === "RECURRENCE-ID") event.replaces = date(value);
    }
    return events;
}

function date(value) {
    const m = value.match(/^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)(Z)?)?/);
    if (!m) return null;
    const n = m.slice(1, 7).map(x => Number(x ?? 0));
    return m[7] ? new Date(Date.UTC(n[0], n[1] - 1, n[2], n[3], n[4], n[5]))
                : new Date(n[0], n[1] - 1, n[2], n[3], n[4], n[5]);
}

function rule(value) {
    const r = {};
    for (const part of value.split(";")) {
        const [k, v] = part.split("=");
        r[k.toUpperCase()] = v;
    }
    return {
        every: r.FREQ,
        interval: Math.max(1, Number(r.INTERVAL ?? 1)),
        count: r.COUNT ? Number(r.COUNT) : Infinity,
        // A date alone means until the end of that day.
        until: !r.UNTIL ? null : r.UNTIL.includes("T") ? date(r.UNTIL) : addDays(date(r.UNTIL), 1),
        days: r.BYDAY ? r.BYDAY.split(",") : [],
        monthDays: r.BYMONTHDAY ? r.BYMONTHDAY.split(",").map(Number) : []
    };
}

function addDays(d, n) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n, d.getHours(), d.getMinutes(), d.getSeconds());
}

// Everything between two dates, in order: [{ title, start, end, allDay, repeats }]
function between(events, from, to) {
    const replaced = {};   // "uid|time" of occurrences that were edited on their own
    for (const e of events) if (e.replaces) replaced[e.uid + "|" + e.replaces.getTime()] = true;

    const found = [];
    const add = (e, start) => {
        const end = e.allDay
            ? addDays(start, Math.max(1, Math.round((e.end - e.start) / 86400000)))
            : new Date(start.getTime() + (e.end - e.start));
        if (start < to && (end > from || start >= from))
            found.push({ title: e.title ?? "", start: start, end: end, allDay: e.allDay, repeats: e.rule !== null || !!e.replaces });
    };
    for (const e of events) {
        if (e.cancelled) continue;
        if (!e.rule) { add(e, e.start); continue; }
        for (const start of repeats(e, to))
            if (!e.skipped.includes(start.getTime()) && !replaced[e.uid + "|" + start.getTime()]) add(e, start);
    }
    return found.sort((a, b) => a.start - b.start || b.allDay - a.allDay);
}

const DAYS = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"];

// The start of each repetition, up to a date.
function repeats(e, to) {
    const r = e.rule, s = e.start, found = [];
    const at = (y, m, d) => new Date(y, m, d, s.getHours(), s.getMinutes(), s.getSeconds());
    let seen = 0;
    for (let step = 0; step < 5000; step++) {
        const n = step * r.interval;
        let group = [], first;
        if (r.every === "DAILY") {
            first = addDays(s, n);
            group = r.days.length === 0 || r.days.includes(DAYS[first.getDay()]) ? [first] : [];
        } else if (r.every === "WEEKLY") {
            first = addDays(s, n * 7 - (s.getDay() + 6) % 7);   // Monday
            const days = r.days.length > 0 ? r.days : [DAYS[s.getDay()]];
            group = days.map(d => addDays(first, (DAYS.indexOf(d.slice(-2)) + 6) % 7));
        } else if (r.every === "MONTHLY") {
            first = at(s.getFullYear(), s.getMonth() + n, 1);
            group = inMonth(first, r, s.getDate(), at);
        } else if (r.every === "YEARLY") {
            first = at(s.getFullYear() + n, s.getMonth(), 1);
            group = inMonth(first, r, s.getDate(), at);
        } else return [s];

        if (first >= to) break;
        for (const d of group.sort((a, b) => a - b)) {
            if (d < s) continue;
            if (r.until && d > r.until || ++seen > r.count) return found;
            found.push(d);
        }
    }
    return found;
}

function inMonth(first, r, day, at) {
    const y = first.getFullYear(), m = first.getMonth(), size = new Date(y, m + 1, 0).getDate();
    if (r.days.length > 0) {
        const found = [];
        for (const spec of r.days) {   // "MO", "2TU" (second) or "-1FR" (last)
            const which = Number(spec.slice(0, -2) || 0), all = [];
            for (let d = 1; d <= size; d++)
                if (DAYS[new Date(y, m, d).getDay()] === spec.slice(-2)) all.push(at(y, m, d));
            if (which === 0) found.push(...all);
            else { const one = all[which > 0 ? which - 1 : all.length + which]; if (one) found.push(one); }
        }
        return found;
    }
    return (r.monthDays.length > 0 ? r.monthDays : [day]).map(d => d < 0 ? size + 1 + d : d)
        .filter(d => d >= 1 && d <= size).map(d => at(y, m, d));
}
