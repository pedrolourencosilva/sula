// Receives the usage statistics of sula (scripts/setup/telemetry.py), on Cloudflare. It keeps the day and the fields below, nothing
// else: the address of who sends is never read, and logs are off (wrangler.toml).
const version = /^(none|\d{1,4}(\.\d{1,4}){1,3})$/;
const fields = {
    sula: version, hyprland: version, quickshell: version,
    distribution: /^[a-z0-9._-]{1,32}$/,
    graphics: /^(amd|intel|nvidia|other)(\+(amd|intel|nvidia|other)){0,3}$/,
    laptop: /^(yes|no)$/,
    screens: /^(1|2|3\+)$/,
    crashes: /^(0|1-2|3\+)$/
};
const names = Object.keys(fields);

// The backups of the database go back 7 days more on the free plan: gone from here at 23, nothing is left at 30.
const days = 23;

export default {
    async fetch(request, env) {
        if (request.method !== "POST") return new Response(null, { status: 405 });
        if (!(Number(request.headers.get("content-length")) <= 1024)) return new Response(null, { status: 413 });
        let said;
        try { said = JSON.parse((await request.text()).slice(0, 1024)); } catch { return new Response(null, { status: 400 }); }
        if (said === null || typeof said !== "object" || Object.keys(said).length !== names.length
            || !names.every(name => typeof said[name] === "string" && fields[name].test(said[name])))
            return new Response(null, { status: 400 });
        await env.DB.prepare(`INSERT INTO records (day, ${names.join(", ")}) VALUES (date('now'), ${names.map(() => "?").join(", ")})`)
            .bind(...names.map(name => said[name])).run();
        return new Response(null, { status: 204 });
    },

    // Once a day: each week that ended is added up, once, by field; then the old records go. Together, or not at all.
    async scheduled(event, env) {
        const week = "date(day, 'weekday 0', '-6 days')";   // its Monday
        const ended = `${week} < date('now', 'weekday 0', '-6 days') AND ${week} NOT IN (SELECT week FROM weeks)`;
        await env.DB.batch([
            ...names.map(name => env.DB.prepare(
                `INSERT INTO sums (week, field, value, computers) SELECT ${week}, '${name}', ${name}, count(*) FROM records WHERE ${ended} GROUP BY 1, 3`)),
            env.DB.prepare(`INSERT INTO weeks (week, computers) SELECT ${week}, count(*) FROM records WHERE ${ended} GROUP BY 1`),
            env.DB.prepare(`DELETE FROM records WHERE day <= date('now', '-${days} days')`)
        ]);
    }
};
