.pragma library

// Works out a sum such as "12*3,5", "(1+2)^2", "sqrt(2)" or "80+20%". Returns null if the text
// is not one. Never runs the text as code.

const functions = {
    sqrt: Math.sqrt, abs: Math.abs, ln: Math.log, log: Math.log10, round: Math.round,
    sin: Math.sin, cos: Math.cos, tan: Math.tan
};
const constants = { pi: Math.PI, "π": Math.PI, e: Math.E };

function split(text) {
    const found = [];
    const piece = /\s*(?:(\d+(?:[.,]\d+)?|[.,]\d+)|([a-zπ]+)|([-+*\/^%()×÷−]))/giy;
    const clean = text.trim();
    while (piece.lastIndex < clean.length) {
        const m = piece.exec(clean);
        if (!m) return null;
        if (m[1]) found.push({ number: Number(m[1].replace(",", ".")) });
        else if (m[2]) found.push({ word: m[2].toLowerCase() });
        else found.push({ sign: { "×": "*", "÷": "/", "−": "-" }[m[3]] ?? m[3] });
    }
    return found;
}

function calculate(text) {
    const list = split(text);
    if (!list || list.length < 2) return null;
    let at = 0, worked = false;
    const is = sign => list[at]?.sign === sign;
    const fail = () => { throw new Error("not a sum"); };

    function value() {
        const t = list[at++];
        if (!t) fail();
        if (t.number !== undefined) return t.number;
        if (t.sign === "(") {
            const inside = sum();
            if (is(")")) at++;
            else if (at < list.length) fail();   // still being written: closes by itself
            return inside;
        }
        if (t.word in constants) return constants[t.word];
        if (t.word in functions && is("(")) { worked = true; return functions[t.word](value()); }
        fail();
    }
    function power() {
        const base = value();
        if (!is("^")) return base;
        at++; worked = true;
        return Math.pow(base, signed());
    }
    function signed() {
        if (is("-")) { at++; return -signed(); }
        if (is("+")) { at++; return signed(); }
        return power();
    }
    const starts = t => t && (t.number !== undefined || t.word || t.sign === "(");
    // "percent" tells whether it is only a percentage: 80+20% is 96.
    function percentage() {
        const v = signed();
        if (!is("%") || starts(list[at + 1])) return { v: v, percent: false };
        at++; worked = true;
        return { v: v / 100, percent: true };
    }
    function product() {
        let left = percentage();
        while (is("*") || is("/") || is("%")) {
            const sign = list[at++].sign;
            const right = percentage().v;
            worked = true;
            left = { v: sign === "*" ? left.v * right : sign === "/" ? left.v / right : left.v % right, percent: false };
        }
        return left;
    }
    function sum() {
        let left = product().v;
        while (is("+") || is("-")) {
            const sign = list[at++].sign === "+" ? 1 : -1;
            const right = product();
            worked = true;
            left += sign * (right.percent ? left * right.v : right.v);
        }
        return left;
    }

    try {
        const result = sum();
        return worked && at === list.length && isFinite(result) ? Number(result.toPrecision(12)) : null;
    } catch (e) {
        return null;
    }
}
