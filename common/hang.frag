#version 440
// The liquid glass (liquid.frag) of the bar and what hangs from it, in one shape: the bar is the half above y = 0, and
// each piece a box that comes out of it with round joins. Every window draws its part. Next to the bar it shows the
// wallpaper, as the bar does, and further down, little by little, the windows behind: there is no seam. Both come from
// small pictures, which it blurs and, in the round edge, bends: Hyprland's blur is off under it, as it costs more.
// The tone follows the light behind, point by point: nothing over the dark, and over the light what the text needs.
// After a change, both: /usr/lib/qt6/bin/qsb --qt6 -o common/hang.frag.qsb common/hang.frag
//                       /usr/lib/qt6/bin/qsb --qt6 -DTURN -o common/hangturn.frag.qsb common/hang.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float density;    // device pixels in one
    float bezel;      // width of the round edge
    float depth;      // how thick the glass is, for that width
    float frost;
    float separate;   // 0 to 1: how far off the bar it is
    float joint;      // 1 to 0: how much of the curve where a piece joins the bar is left
    float leave;      // 0 to 1, for the bar: how much of its edge is back where a piece was
    float alone;      // 1: only a piece, with no bar
    float rise;       // where its top is, while it leaves the bar
    float faceMip;
    float faceSpread;
    float clarityActive;
    float fringe;
    float rim;
    float mirror;
    float around;
    float blend;      // how far down the wallpaper gives way to the windows
    float seen;       // 0 to 1: the picture of the wallpaper came
    float shown;      // 0 to 1: and that of the screen
    float cap;        // the most light left behind the text
    float diffuseBevel;  // the wider, softer refraction of the settings panel
    float opticFrom;  // while the material changes: the optic before, and how far the new one is over it
    float turn;
    float optic;      // 0 the glass above; 1 regular, 2 clear, 3 and 4 dark Regular, 5 light Regular, 6 and 7 the same made dark (Options.liquidOptic)
    float thick;      // regular: 0 for a control or the bar, 1 for the settings panel
    float half_;      // clear: half the height of the piece
    float softLod;    // regular: how far apart the reads of the blurred pictures are for the largest pieces, in pixels
    vec4 stain;       // dark: what it goes to, black or the wallpaper's colour ("tinted")
    float lift;       // light: how much of the dark behind it keeps (Options.lightLift; Apple 0.47)
    vec2 size;
    vec2 origin;      // of this item, along the bar and away from it (on top: from the left of the screen and the bottom of the bar)
    float turned;     // 1: the bar stands at a side, and along it is down the screen
    vec2 lamp;        // where the light comes from, along the bar and away from it
    vec4 wall;        // from there to the picture: offset and scale (Place.picture)
    vec4 view;        // the same, to the picture of the screen
    vec4 fallbackBackdrop; // replaces the missing wallpaper in a detached menu
    vec4 tint;        // the bar's colour. a: how solid
    vec4 piece0;      // what hangs: left, right, bottom, radius of its corners. None with a radius under 0
    vec4 piece1;
    vec4 piece2;
    float loaded;     // the wallpaper is there: `seen` without its way, for what an `if` reads
    float slabs;      // alone: how many plates it is cut into, 0 for one whole piece
    vec4 slab0;       // left, right, top, bottom
    vec4 slab1;       // left, right, top, bottom
    vec4 slab2;       // left, right, top, bottom
    vec4 slab3;       // left, right, top, bottom
    vec4 slab4;       // left, right, top, bottom
    vec4 slab5;       // left, right, top, bottom
#ifdef TURN
    float come;       // another wallpaper: how far it has come over the one before
    vec4 wallBefore;
#endif
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D screenshot;
layout(binding = 3) uniform sampler2D softScreenshot;   // the screen blurred once, read whole (pieces/Softened.qml)
#ifdef TURN
layout(binding = 4) uniform sampler2D before;
#endif

vec2 onto(vec2 p, vec4 map) { return clamp(map.xy + (turned > 0.0 ? p.yx : p) * map.zw, 0.0, 1.0); }   // to a picture
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
// The optic being drawn. With TURN (hangturn.frag.qsb, only while the material or the wallpaper changes) `opticFrom` is drawn too: in one
// shader for both, the settings lost twice the frames as they opened, with nothing to blend.
#ifdef TURN
float now;
#else
#define now optic
#endif
bool clarity() { return clarityActive > 0.0 && now < 4.5; }

float one(vec2 p, vec4 g, float least) {   // the bar and a piece; inside, corners under `least` are rounder: no crease
    float r = min(max(g.w, least), 0.5 * (g.y - g.x));
    vec2 q = vec2(abs(p.x - 0.5 * (g.x + g.y)) - 0.5 * (g.y - g.x), p.y - g.z) + r;
    float box = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    float j = g.w * joint;
    vec2 u = max(j - vec2(p.y, box), 0.0);
    return max(j, min(p.y, box)) - length(u);
}
float plate(vec2 p, vec4 g, float least) {   // one of the plates, uncovered as the whole grows
    vec2 low = vec2(g.x, g.z), high = vec2(g.y, min(g.w, piece0.z)), half_ = 0.5 * (high - low);
    float gone = 1e4 * step(min(half_.x, half_.y), 0.5);   // not yet uncovered. No `if`: see `paper`
    half_ = max(half_, 0.5);
    float r = min(max(piece0.w, least), min(half_.x, half_.y));
    vec2 q = abs(p - 0.5 * (low + high)) - half_ + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r + gone;
}
float sdf(vec2 p, float least) {
    if (alone > 0.0 && slabs > 0.0) {
        float d = plate(p, vec4(slab0.xy, slab0.z + rise, slab0.w), least);
        if (slabs > 0.5) d = min(d, plate(p, slab1, least));
        if (slabs > 1.5) d = min(d, plate(p, slab2, least));
        if (slabs > 2.5) d = min(d, plate(p, slab3, least));
        if (slabs > 3.5) d = min(d, plate(p, slab4, least));
        if (slabs > 4.5) d = min(d, plate(p, slab5, least));
        return d;
    }
    if (alone > 0.0) {
        vec2 halfBox = vec2(piece0.y - piece0.x, piece0.z - rise) * 0.5;
        float r = min(max(piece0.w, least), min(halfBox.x, halfBox.y));
        vec2 q = abs(p - vec2(piece0.x + halfBox.x, rise + halfBox.y)) - halfBox + r;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    }
    float d = p.y;
    // No `if` on whether there is one: its corners grow as it opens (see `paper`)
    d = min(d, mix(one(p, piece0, least), 1e4, step(piece0.w, -0.5)));
    d = min(d, mix(one(p, piece1, least), 1e4, step(piece1.w, -0.5)));
    d = min(d, mix(one(p, piece2, least), 1e4, step(piece2.w, -0.5)));
    return mix(d, p.y, leave);
}
vec3 wallpaper(vec2 p, float level) {
    vec3 c = textureLod(source, onto(p, wall), level).rgb;
#ifdef TURN
    if (come < 1.0) c = mix(textureLod(before, onto(p, wallBefore), level).rgb, c, come);
#endif
    return c;
}
vec3 paper(vec2 p, float level) {
    // Detached: the selected optic's own backdrop until the wallpaper has come, then it fades in. With no `if` on `seen`: Mesa compiles
    // the shader again for each value of a uniform that an `if` reads. With those that move on a spring, opening took four times the CPU.
    if (alone > 0.0) return mix(fallbackBackdrop.rgb, wallpaper(p, level), seen);
    return wallpaper(p, level);
}
vec3 desk(vec2 p, float level) { return textureLod(screenshot, onto(p, view), level).rgb; }
vec3 both(vec2 p, float level, float s) {
    if (s <= 0.0) return paper(p, level);
    if (s >= 1.0) return desk(p, level);
    return mix(paper(p, level), desk(p, level), s);
}
vec3 blurred(vec2 p, float s) {   // what is behind, far out of focus: a coarse mipmap, with its squares smoothed away
    float o = clarity() ? faceSpread : 13.0;
    float level = clarity() ? faceMip : 4.3;
    return 0.25 * (both(p + vec2(-o, -o * 0.4), level, s) + both(p + vec2(o * 0.4, -o), level, s)
                 + both(p + vec2(o, o * 0.4), level, s) + both(p + vec2(-o * 0.4, o), level, s));
}
vec3 bent(vec2 p, vec2 shift, float s, float level, int pairs) {   // what the edge bends, with its colours a little apart. Soft enough for text to leave no letters
    vec3 sum = vec3(0.0);
    for (int i = 0; i < pairs; i++) {
        float r = frost * sqrt((float(i) + 0.5) / float(pairs)), a = float(i) * 2.39996;
        vec2 at = p + r * vec2(cos(a), sin(a));
        vec3 near = both(at - shift * (1.0 - fringe), level, s), far = both(at - shift * (1.0 + fringe), level, s);
        sum += vec3(near.r, 0.5 * (near.g + far.g), far.b);
    }
    return sum / float(pairs);
}
float needed(vec3 c) {   // how much of the bar's colour this needs over it, for the text
    float light = dot(c, LUMA), dark = dot(tint.rgb, LUMA), knee = 0.6 * cap;
    float kept = light < knee ? light : knee + (cap - knee) * (1.0 - exp((knee - light) / (cap - knee)));
    return mix(clamp((light - kept) / max(light - 0.6 * dark, 0.02), 0.0, 1.0), 1.0, tint.a);
}

// The regular and clear optics, which only options.json offers. Fitted to Apple's WWDC25 "Meet Liquid Glass": the edge bends what is behind
// inwards, most at the rim, as the split at 2:34; the regular face is blurred once, its colour kept as the light is held
// under the text. Their numbers are here and not in Theme, as no material uses them.
vec3 softBoth(vec2 p, float s) {   // the wallpaper by the bar from its mipmap; the screen from its picture blurred once
    if (clarity()) return both(p, faceMip - 0.8, s);
    if (s <= 0.0) return paper(p, 3.5);
    vec3 screen = textureLod(softScreenshot, onto(p, view), 0.0).rgb;
    return s >= 1.0 ? screen : mix(paper(p, 3.5), screen, s);
}
vec3 softer(vec2 p, float r, float s) {   // larger pieces scatter more: four reads around, r apart
    if (r < 0.5) return softBoth(p, s);
    return 0.25 * (softBoth(p + vec2(-r, -0.4 * r), s) + softBoth(p + vec2(0.4 * r, -r), s)
                 + softBoth(p + vec2(r, 0.4 * r), s) + softBoth(p + vec2(-0.4 * r, r), s));
}
vec3 vivid(vec3 c, vec3 was, float veil) {   // under the veil, the colour of what is behind stays: Apple's vibrancy
    float l = dot(c, LUMA);
    vec3 o = c + (was - dot(was, LUMA)) * veil * (1.0 - tint.a);
    float m = min(o.r, min(o.g, o.b));
    return m < 0.0 ? l + (o - l) * (l / max(l - m, 1e-4)) : o;
}
// Apple's light Regular (optic 5), measured on session 219 (the panel over grey and black, 4:26; the menu over the flower,
// 7:16; the edit menu over a white page, 14:00): the light of what is far around lifted towards white, 1 - 0.47 of what
// is left; the light of what is near kept at 0.15 of how it differs from that (0.4 here, to see more of what is
// behind); its colour at 0.55, and 0.15 of the colour
// far around (the flower's yellow warms the whole menu). Dark text reads on it.
vec3 lightGlass(vec3 near, vec3 around) {
    // Large pieces are thicker glass (Apple): the settings panel keeps Apple's 0.15 of what is near, so a busy page
    // behind it leaves no blots under the text
    float l = dot(near, LUMA), wide = dot(around, LUMA), L = max(1.0 - lift * (1.0 - wide), 0.78) + mix(0.4, 0.15, thick) * (l - wide);
    vec3 o = L + (near - l) * 0.55 + (around - wide) * 0.15;
    float lo = min(o.r, min(o.g, o.b)), hi = max(o.r, max(o.g, o.b));   // a colour past black or white keeps its hue
    if (lo < 0.0) o = L + (o - L) * (L / max(L - lo, 1e-4));
    if (hi > 1.0) o = L + (o - L) * ((1.0 - L) / max(hi - L, 1e-4));
    return o;
}
// The same model made dark (optic 6): the mirror of the light glass, what is far around
// keeps 1 - lift of its light (Apple's dark Regular keeps more and looks grey), never past the cap white text
// needs; what is near as the light glass. Of the colour about a fifth as much: this dark, all of it made the glass blue under
// a blue sky. White text reads on it.
vec3 darkGlass(vec3 near, vec3 around) {
    // "tinted" (optic 7): it goes towards the wallpaper's colour instead of black, the same share
    float ls = dot(stain.rgb, LUMA);
    float l = dot(near, LUMA), wide = dot(around, LUMA), L = max(clamp((1.0 - lift) * wide + lift * ls, 0.1 /* never past this dark: over a black window the change was too much */, cap) + mix(0.4, 0.15, thick) * (l - wide), 0.0);
    float hue = now > 6.5 ? 1.0 : 0.21;
    vec3 o = L + ((near - l) * 0.55 + (around - wide) * 0.15) * hue + (stain.rgb - ls) * lift;
    float lo = min(o.r, min(o.g, o.b)), hi = max(o.r, max(o.g, o.b));
    if (lo < 0.0) o = L + (o - L) * (L / max(L - lo, 1e-4));
    if (hi > 1.0) o = L + (o - L) * ((1.0 - L) / max(hi - L, 1e-4));
    return o;
}
// The edge of the Wallpaper material: its colour made lighter, held so that a strong one (red, teal) does not glow as neon
vec3 edgeOf(vec3 c) {
    c = clamp(c * 4.0, 0.0, 1.0);
    float most = max(c.r, max(c.g, c.b)), least = min(c.r, min(c.g, c.b));
    c = most - (most - c) * min(1.0, 0.53 * most / max(most - least, 1e-4));
    return c * min(1.0, 0.51 / max(dot(c, vec3(0.299, 0.587, 0.114)), 1e-4));
}
// No lighter than the dimmed text (white at 0.75) can be read over, 4.5:1: past that it gets darker with its colour kept, and
// nothing changes under it. The light is the one that contrast is measured with, which a strong blue or green has less or more of than it looks.
vec3 readable(vec3 c) {
    const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
    if (dot(c * c, Y) < 0.095) return c;   // most of it: no powers to work out
    float light = dot(pow(max(c, 0.0), vec3(2.2)), Y), knee = 0.095, most = 0.103;
    return light < knee ? c : c * pow((knee + (most - knee) * (1.0 - exp((knee - light) / (most - knee)))) / light, 1.0 / 2.2);
}
void trialOptic(vec2 p, float d, float cover) {
    float s = shown * mix(smoothstep(0.0, blend, p.y), 1.0, separate);
    bool clear = now > 1.5 && now < 2.5, pale = now > 4.5, night = now > 5.5;
    float k = clear ? 0.0 : thick * mix(smoothstep(0.0, 24.0, p.y), 1.0, separate);   // the bar's own thickness where a menu joins it
    float w = clear ? 0.37 * half_ : 12.0 + 10.0 * k;
    float inside = sdf(p, w);
    float depth = -inside, t = clamp(depth / w, 0.0, 1.0), u = 1.0 - t;
    float spread = softLod * k;
    vec3 face = softer(p, spread, s);   // only for the tone: smooth, with no letters
    float cap_ = clear ? 0.5 : cap;
    vec3 c;
    if (depth >= w) c = clear ? both(p, 0.0, s) : face;
    else {
        const vec2 e = vec2(0.5, 0.0);
        vec2 n = vec2(sdf(p + e.xy, w) - sdf(p - e.xy, w), sdf(p + e.yx, w) - sdf(p - e.yx, w));
        n /= max(length(n), 0.001);
        float shift = clear ? 0.74 * half_ * pow(u, 1.67) + 0.56 * half_ * exp(-depth / max(0.011 * half_, 0.3))
                            : (6.0 + 8.0 * k) * pow(u, 1.67) + (3.0 + 4.0 * k) * exp(-depth / 1.6);
        vec2 at = p - n * shift;
        // A clear piece bends what is behind as it is; a regular one bends it blurred, so text leaves no letters
        vec3 near = clear ? both(at + n * shift * 0.03, 0.0, s) : softBoth(at + n * shift * 0.03, s);
        vec3 far = clear ? both(at - n * shift * 0.03, 0.0, s) : softBoth(at - n * shift * 0.03, s);
        c = vec3(near.r, 0.5 * (near.g + far.g), far.b);
        if (!clear) c = mix(c, face, smoothstep(0.5, 1.0, t));   // into the face with no step where the edge ends
        // the colours around, in the edge, as the glass above
        vec3 round_ = both(p + n * (around * 0.2 + depth), 3.0, s) * 0.6 + both(p + n * (around * 0.7 + depth), 3.0, s) * 0.4;
        float sheen = 1.0 - 0.8 * smoothstep(0.2, 0.6, dot(round_, LUMA));
        round_ = max(mix(vec3(dot(round_, LUMA)), round_, 1.6), 0.0);
        if (!pale) c += round_ * mirror * sheen * (1.0 - 0.7 * smoothstep(0.3, 0.8, dot(face, LUMA))) * seen * 0.5 * u * u * u * (1.0 - clamp(c, 0.0, 1.0));
    }
    if (pale) {
        // What is far around: one read of a mip about 64 px wide. Less transparent, it goes to the bar's colour (Light: paper)
        // tint comes premultiplied (Qt): over the glass as it is, or a half transparent one dips dark before turning solid
        vec3 glass = (night ? darkGlass(c, both(p, 6.0, s)) : lightGlass(c, both(p, 6.0, s))) * (1.0 - tint.a) + tint.rgb;
        // The rim, about 1.3 px: the glass made lighter, towards a warm white (the flower: 255,241,206 over yellow)
        // Apple's is brightest about a point in from the edge, and fades in two more (measured over grey and the flower)
        float ring = (-d - 1.0) / 0.8, lit = max(exp(-ring * ring), 0.3 * exp(-max(-d, 0.0) / 2.5));
        // dark: the rim of the light glass, about half as strong: the glass itself made lighter
        // tinted: the wallpaper's colour made lighter, not white
        if (now > 6.5) glass = mix(glass, edgeOf(stain.rgb), max(0.36 * exp(-ring * ring), 0.21 * exp(-max(-d, 0.0) / 7.0)));
        else glass = mix(glass, clamp(night ? glass + 0.3 : glass * 0.73 + 0.345, 0.0, 1.0), night ? 0.45 * lit : lit);
        fragColor = vec4(glass, 1.0) * (cover * qt_Opacity);
        return;
    }
    // The tone: what the text needs, from the blurred face so a clear piece is not dimmed letter by letter
    float light = dot(face, LUMA), knee = 0.6 * cap_, dark = dot(tint.rgb, LUMA);
    float kept = light < knee ? light : knee + (cap_ - knee) * (1.0 - exp((knee - light) / (cap_ - knee)));
    bool r4 = now > 2.5;   // Apple's dark Regular, 14:00 of the session: what is behind darkens by 1 - 0.55 of its light
    if (r4) kept = min(kept, light * (1.0 - 0.55 * light));
    float veil = mix(clamp((light - kept) / max(light - 0.6 * dark, 0.02), 0.0, 1.0), 1.0, tint.a);
    if (clarity() && !clear && depth < w)
        veil = max(veil, needed(c));   // bright details in a less diffuse bevel still need the text's contrast
    vec3 plate = vivid(mix(c, tint.rgb, veil), c, clear ? 0.0 : veil);
    // A thin light on the rim, about a point wide, brighter where it faces the light (both ways)
    float facing = abs(dot(normalize(vec2(sdf(p + vec2(0.5, 0.0), 0.0) - sdf(p - vec2(0.5, 0.0), 0.0),
                                          sdf(p + vec2(0.0, 0.5), 0.0) - sdf(p - vec2(0.0, 0.5), 0.0)) + 1e-5), lamp));
    if (r4) {
        plate = readable(plate);
        // Apple's rim is what is behind, made much lighter (yellow gives a light yellow, black a faint grey), about
        // 1.5 px wide and brightest where it faces the light. optic 4: the same at half strength.
        vec3 lit = clamp(c * 1.5 + 0.09, 0.0, 1.0);
        float a = (now > 3.5 ? 0.45 : 0.9) * exp(-max(-d, 0.0) / 1.2) * (0.55 + 0.45 * facing * facing);
        plate = mix(plate, lit, a);
    } else {
        float shine = rim * 0.85 * exp(-max(-d, 0.0)) * (0.3 + 0.7 * facing * facing);
        plate = shine + plate * (1.0 - shine);
    }
    fragColor = vec4(plate, 1.0) * (cover * qt_Opacity);
}
void main() {
#ifdef TURN
    now = optic;
#endif
    vec2 p = qt_TexCoord0 * size + origin;
    float d = sdf(p, 0.0);
    float cover = clamp(0.5 - d * density, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    if (now > 0.5 && (loaded > 0.0 || alone > 0.0)) {
        trialOptic(p, d, cover);
#ifdef TURN
        if (turn < 1.0 && opticFrom > 0.5) {
            vec4 next = fragColor;
            now = opticFrom;
            trialOptic(p, d, cover);
            fragColor = mix(fragColor, next, turn);
        }
#endif
        return;
    }
    float s = shown * mix(smoothstep(0.0, blend, p.y), 1.0, separate);
    vec3 soft = blurred(p, s);
    float light = dot(soft, LUMA), veil = needed(soft);
    vec4 plate = vec4(mix(soft, tint.rgb, veil), 1.0);
    bool diffuse = diffuseBevel > 0.0;
    float width = diffuse ? 1.60 * bezel : bezel;
    float inside = sdf(p, bezel);
    if (inside < -width) { fragColor = plate * (cover * qt_Opacity); return; }   // most of it

    const vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(sdf(p + e.xy, bezel) - sdf(p - e.xy, bezel), sdf(p + e.yx, bezel) - sdf(p - e.yx, bezel));
    n /= max(length(n), 0.001);
    float t = clamp(-inside / width, diffuse ? 0.0 : 0.02, 1.0), u = 1.0 - t;
    vec3 c;
    float clear;
    if (diffuse) {
        // Curve the backdrop through the shoulder, with zero offset at both ends.
        float shoulder = sin(3.14159265 * t);
        float shift = 0.28 * width * shoulder;
        c = bent(p, n * shift, s, mix(4.3, 1.9, shoulder), 3);
        clear = 0.91 * shoulder * seen;
    } else {
        float thick = bezel * depth;
        float h = pow(1.0 - u * u * u * u, 0.25);
        float a = atan(t >= 1.0 ? 0.0 : u * u * u / (h * h * h) * thick / bezel), b = asin(sin(a) / 1.5);
        float most = bezel * 2.5;
        float shift = most * (1.0 - exp(-tan(a - b) * (h * thick + thick) / most));
        c = bent(p, n * shift, s, mix(4.3, 3.3, u) + (clarity() ? faceMip - 4.3 : 0.0), 5);   // as soft as the middle where they meet
        clear = 0.85 * smoothstep(0.0, 1.0, u) * seen;
    }
    float glare = smoothstep(0.3, 0.8, light);   // over the light the edge stays with the middle
    plate = mix(plate, vec4(mix(c, tint.rgb, max(veil, needed(c))), 1.0), clear);   // the same tone as the middle, or what is light beside the menu would light up a corner

    float edge = u * u * u;   // the same all around: corners that caught more light stood out
    vec3 near = both(p + n * (around * 0.2 - d), 3.0, s) * 0.6 + both(p + n * (around * 0.7 - d), 3.0, s) * 0.4;
    float sheen = 1.0 - 0.8 * smoothstep(0.2, 0.6, dot(near, LUMA));
    near = max(mix(vec3(dot(near, LUMA)), near, 1.6), 0.0);
    plate.rgb += near * mirror * sheen * (1.0 - 0.7 * glare) * seen * 0.5 * edge * (1.0 - clamp(plate.rgb, 0.0, 1.0));
    if (diffuse) {
        float relief = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.21, 0.79, t));
        float direction = dot(n, vec2(-0.57, 0.82));
        plate.rgb = clamp(plate.rgb + 0.014 * relief * direction * glare * seen, 0.0, 1.0);
    } else {
        float lit = smoothstep(-1.7, -0.7, d) * 0.55;
        float shine = rim * lit * 0.75;
        plate = vec4(shine) + plate * (1.0 - shine);
    }
    fragColor = plate * (cover * qt_Opacity);
}
