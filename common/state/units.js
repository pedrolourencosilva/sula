.pragma library

// Turns "10 km in miles" or "10 km" into other units. The words come from assets/names/units, in English and in the
// language of the system; the symbols are here. US measures for the kitchen, as most recipes in English.

const kinds = {   // how many of the first unit each one is
    length: { m: 1, nm: 1e-9, "µm": 1e-6, mm: 1e-3, cm: 1e-2, km: 1e3, in: 0.0254, ft: 0.3048, yd: 0.9144, mi: 1609.344, nmi: 1852 },
    mass: { g: 1, mg: 1e-3, kg: 1e3, t: 1e6, oz: 28.349523125, lb: 453.59237, st: 6350.29318 },
    temperature: { K: 1, "°C": 1, "°F": 5 / 9 },
    volume: { l: 1, ml: 1e-3, cl: 1e-2, dl: 0.1, "m³": 1e3, tsp: 0.00492892159375, tbsp: 0.01478676478125, "fl oz": 0.0295735295625,
        cup: 0.2365882365, pt: 0.473176473, qt: 0.946352946, gal: 3.785411784 },
    area: { "m²": 1, "cm²": 1e-4, "km²": 1e6, ha: 1e4, acre: 4046.8564224, "sq in": 0.00064516, "sq ft": 0.09290304, "sq mi": 2589988.110336 },
    speed: { "m/s": 1, "km/h": 1 / 3.6, mph: 0.44704, kn: 1852 / 3600 },
    data: { B: 1, bit: 1 / 8, kB: 1e3, MB: 1e6, GB: 1e9, TB: 1e12, PB: 1e15, KiB: 1024, MiB: 1048576, GiB: 1073741824, TiB: 1099511627776 },
    time: { s: 1, ms: 1e-3, min: 60, h: 3600, d: 86400, wk: 604800, mo: 2629746, yr: 31556952 }
};
const zero = { "°C": 273.15, "°F": 459.67 * 5 / 9 };   // where each scale starts, in kelvin
// What to show when no unit is asked for
const likely = {
    nm: ["µm", "mm"], "µm": ["mm", "nm"], mm: ["in", "cm", "m"], cm: ["in", "ft", "m"], m: ["ft", "yd", "km"], km: ["mi", "m", "ft"],
    in: ["cm", "mm", "ft"], ft: ["m", "cm", "in"], yd: ["m", "ft"], mi: ["km", "m", "nmi"], nmi: ["km", "mi"],
    mg: ["g", "oz"], g: ["oz", "kg", "lb"], kg: ["lb", "oz", "st"], t: ["kg", "lb"], oz: ["g", "lb"], lb: ["kg", "oz", "g"], st: ["kg", "lb"],
    "°C": ["°F", "K"], "°F": ["°C", "K"], K: ["°C", "°F"],
    ml: ["fl oz", "cup", "tbsp"], cl: ["ml", "fl oz"], dl: ["ml", "cup"], l: ["gal", "fl oz", "cup"], "m³": ["l", "gal"],
    tsp: ["ml", "tbsp"], tbsp: ["ml", "tsp"], "fl oz": ["ml", "cup"], cup: ["ml", "fl oz", "tbsp"], pt: ["ml", "l", "cup"], qt: ["l", "cup"], gal: ["l", "qt"],
    "cm²": ["sq in", "m²"], "m²": ["sq ft", "ha", "acre"], "km²": ["sq mi", "ha", "acre"], ha: ["acre", "m²", "km²"], acre: ["ha", "m²"],
    "sq in": ["cm²"], "sq ft": ["m²"], "sq mi": ["km²", "acre"],
    "m/s": ["km/h", "mph"], "km/h": ["mph", "m/s", "kn"], mph: ["km/h", "m/s"], kn: ["km/h", "mph"],
    bit: ["B"], B: ["bit", "KiB"], kB: ["KiB", "MB"], MB: ["MiB", "GB"], GB: ["GiB", "MB", "TB"], TB: ["TiB", "GB"], PB: ["TB"],
    KiB: ["kB", "MiB"], MiB: ["MB", "GiB"], GiB: ["GB", "MiB"], TiB: ["TB", "GiB"],
    ms: ["s"], s: ["min", "ms"], min: ["h", "s"], h: ["min", "s", "d"], d: ["h", "wk", "min"], wk: ["d", "h"], mo: ["d", "wk"], yr: ["d", "wk", "h"]
};
const others = {   // other ways to write the symbols, in lower case
    um: "µm", "μm": "µm", "\"": "in", "'": "ft", c: "°C", f: "°F", "ºc": "°C", "ºf": "°F", k: "K", kgs: "kg", lbs: "lb", gr: "g",
    cc: "ml", m3: "m³", floz: "fl oz", cm2: "cm²", m2: "m²", km2: "km²", sqm: "m²", ac: "acre", in2: "sq in", ft2: "sq ft", sqft: "sq ft", mi2: "sq mi",
    kmh: "km/h", kph: "km/h", ms: "ms", kt: "kn", kts: "kn", sec: "s", secs: "s", mins: "min", hr: "h", hrs: "h", y: "yr", bits: "bit", litre: "l", litres: "l",
    metre: "m", metres: "m", kilometre: "km", kilometres: "km", centimetre: "cm", centimetres: "cm", millimetre: "mm", millimetres: "mm"
};
// "in", "to" and "=" always work
const joins = {
    pt: "em para", es: "en a", fr: "en a", de: "in nach zu", it: "in a", nl: "in naar", sv: "i till", da: "i til", no: "i til", fi: "", pl: "w na do",
    cs: "v na", ro: "in la", hu: "", tr: "", ru: "в на", uk: "в у на", el: "σε", id: "ke dalam", vi: "sang", ar: "الى", he: "ל ב", hi: "", ja: "", ko: "", zh: "到"
};

function plain(text) { return text.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, ""); }

// The units by what may be written; `words` are the files of assets/names/units, English first.
function prepare(words, language) {
    const units = {}, exact = {}, names = {};
    const add = (word, unit) => { if (word && !(word in units)) units[word] = unit; };
    for (const kind in kinds) for (const unit in kinds[kind]) { exact[unit] = unit; add(plain(unit), unit); }
    for (const word in others) add(word, others[word]);
    for (const file of words) for (const unit in file) for (const word of file[unit]) add(word, unit);
    for (const unit in words[0] ?? {}) names[unit] = words[0][unit][0];
    Object.assign(names, { KiB: "kibibytes", MiB: "mebibytes", GiB: "gibibytes", TiB: "tebibytes" });
    return { units: units, exact: exact, names: names, joins: ["in", "to", "as", "=", "->", "→", ...(joins[language] ?? "").split(" ")].filter(j => j) };
}
function kindOf(unit) { return Object.keys(kinds).find(kind => unit in kinds[kind]); }

// May be a number and a unit: worth reading the names for.
function looksLike(text) { return /^\s*[-−]?[\d.,][\d.,\s]*[^\d.,\s+*\/^%()×÷−-]/.test(text); }

function number(value, comma) {
    if (value === 0) return "0";
    const size = Math.abs(value);
    const text = size >= 1e15 || size < 1e-6 ? value.toExponential(4).replace(/\.?0+e/, "e")
        : size >= 1e5 ? String(Math.round(value)) : String(Number(value.toPrecision(size >= 1e4 ? 6 : 5)));
    return comma ? text.replace(".", ",") : text;
}
function convert(value, from, to) {
    const kind = kinds[kindOf(from)];
    return (value * kind[from] + (zero[from] ?? 0) - (zero[to] ?? 0)) / kind[to];
}

// [{ text, name }], best first; one alone when the unit wanted is written. Null when it is not a measure.
function find(text, known) {
    const parts = /^\s*([-−]?(?:\d{1,3}(?:[ \u00a0\u202f]\d{3})+|\d+)?(?:[.,]\d+)?)\s*(\D.*)$/.exec(text);
    if (!parts || !/\d/.test(parts[1])) return null;
    const value = Number(parts[1].replace(/[ \u00a0\u202f]/g, "").replace("−", "-").replace(",", "."));
    const unitOf = word => known.exact[word.trim()] ?? known.units[plain(word.trim()).replace(/\s+/g, " ")] ?? null;
    const rest = parts[2].trim();
    let from = null, to = null;
    const words = rest.split(/\s+/);
    // "in" may join or be a unit: "10 in in cm"
    for (let i = 1; i < words.length && !from; i++) {
        if (!known.joins.includes(plain(words[i]))) continue;
        const left = unitOf(words.slice(0, i).join(" "));
        if (!left) continue;
        const right = unitOf(words.slice(i + 1).join(" "));
        if (right && kindOf(right) === kindOf(left)) { from = left; to = right; }
        else if (i === words.length - 1 && !unitOf(rest)) from = left;   // the rest is still being written
    }
    if (!from) from = unitOf(rest);
    if (!from) {   // the unit wanted, half written: what is known stays
        const at = words.findIndex((word, i) => i > 0 && known.joins.includes(plain(word)));
        if (at > 0) from = unitOf(words.slice(0, at).join(" "));
        const target = at > 0 ? plain(words.slice(at + 1).join(" ")) : "";
        if (from && ![...Object.keys(known.units)].some(word => word.startsWith(target) && kindOf(known.units[word]) === kindOf(from))) return null;
    }
    if (!from) return null;
    const comma = parts[1].includes(",");
    return (to ? [to] : likely[from]).map(unit => ({ text: number(convert(value, from, unit), comma) + " " + unit, name: known.names[unit] ?? unit, asked: to !== null }));
}
