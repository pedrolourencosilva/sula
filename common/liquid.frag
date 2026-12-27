#version 440
// The clear glass of the dock and the window switcher (pieces/AppGlass.qml): what is behind it shows through, sharp and live.
// Only a little of the bar's colour, the light on its round edge, and its shadow. It reads no picture.
// After a change, both: /usr/lib/qt6/bin/qsb --qt6 -o common/liquid.frag.qsb common/liquid.frag
//                       /usr/lib/qt6/bin/qsb --qt6 -DTURN -o common/liquidturn.frag.qsb common/liquid.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float bezel;      // width of the round edge
    float rim;        // strength of the light on the edge
    float density;    // device pixels in one
    float pad;        // room around the plate, for its shadow
    float bend;       // 0 to 1: the glass takes form
    float dim;        // how much of `tint` it has
    float shadow;
    float glow;       // light that comes in through the edge
    float white;      // a trace of it over all the glass
    float names;      // the height at the bottom with text on it
    float ground;     // how much more of `tint` is under that text
    vec2 size;
    vec4 tint;        // the bar's colour. a: how solid
    float clearOptic; // Options.dockOptic "clear": Apple's Clear, what is behind bent at the edge
    float half_;      // half the smaller side: the bend scales with it, as measured at 2:34 of WWDC25 session 219
    vec2 place;       // the glass's top left on the screen
    vec4 wall;        // the wallpaper as the screen crops it: uv = wall.xy + screen point * wall.zw
    float behindOn;   // 0 the wallpaper, 1 the windows' picture, blurred (pieces/Underneath.qml); between, on a spring
    vec4 behindMap;   // uv = behindMap.xy + screen point * behindMap.zw
    float painted;    // the solid materials' Clear (same option): Apple's dark glass, flat, from what is behind;
                      // 1 under grey (Dark), 2 under the wallpaper's colour (Wallpaper); 3 Apple's light Regular (dockOptic "light")
    vec4 hue;         // black glass of the liquid dock (Options.dockTint): its colour, whole; a 0 when off
    vec4 stain;       // dark: what it goes to, black or the wallpaper's colour ("tinted")
    float lift;       // light: how much of the dark behind it keeps (Options.lightLift; Apple 0.47)
    float turn;       // while the material changes: how far the new look is over the one before, which is these three
    float paintedFrom;
    float clearFrom;
    vec4 stainFrom;
};
layout(binding = 1) uniform sampler2D paper;
layout(binding = 2) uniform sampler2D behind;

// The look being drawn. With TURN (liquidturn.frag.qsb, only while the material changes) both are, one over the other.
#ifdef TURN
float paintedNow, clearNow;
vec4 stainNow;
#else
#define paintedNow painted
#define clearNow clearOptic
#define stainNow stain
#endif

vec3 seen(vec2 there, float lod) {   // what is behind a point of the screen: the wallpaper, the windows' picture, or on the way
    vec3 w = behindOn < 0.999 ? textureLod(paper, clamp(wall.xy + there * wall.zw, 0.0, 1.0), lod).rgb : vec3(0.0);
    vec3 b = behindOn > 0.001 ? texture(behind, clamp(behindMap.xy + there * behindMap.zw, 0.0, 1.0)).rgb : vec3(0.0);
    return mix(w, b, behindOn);
}
vec3 hsl(vec3 c) {
    float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)), l = (hi + lo) * 0.5, d = hi - lo;
    if (d < 1e-5) return vec3(0.0, 0.0, l);
    float s = l < 0.5 ? d / (hi + lo) : d / (2.0 - hi - lo);
    float h = c.r == hi ? (c.g - c.b) / d : c.g == hi ? 2.0 + (c.b - c.r) / d : 4.0 + (c.r - c.g) / d;
    return vec3(fract(h / 6.0), s, l);
}
vec3 rgb(vec3 c) {
    vec3 k = mod(vec3(0.0, 8.0, 4.0) + c.x * 12.0, 12.0);
    return c.z - c.y * min(c.z, 1.0 - c.z) * clamp(min(k - 3.0, 9.0 - k), -1.0, 1.0);
}

float sdf(vec2 p, float r) {
    vec2 q = abs(p) - size * 0.5 + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
void draw() {
    vec2 at = qt_TexCoord0 * (size + 2.0 * pad) - pad, p = at - size * 0.5;
    float d = sdf(p, radius);
    float cover = clamp(0.5 - d * density, 0.0, 1.0);

    float far = clamp(1.0 - (sdf(p - vec2(0.0, pad * 0.22), radius) + pad * 0.25) / pad, 0.0, 1.0);
    vec4 under = vec4(0.0, 0.0, 0.0, clamp(shadow * bend * far * far, 0.0, 1.0));
    if (cover <= 0.0) { fragColor = under * qt_Opacity; return; }

    const vec2 e = vec2(0.5, 0.0);
    float soft = min(max(radius, bezel), min(size.x, size.y) * 0.5);   // inside, corners under the edge's width are rounder: no crease
    vec2 n = vec2(sdf(p + e.xy, soft) - sdf(p - e.xy, soft), sdf(p + e.yx, soft) - sdf(p - e.yx, soft));
    n /= max(length(n), 0.001);
    float u = 1.0 - clamp(-sdf(p, soft) / bezel, 0.0, 1.0);

    if (paintedNow > 4.5) {
        // Apple's dock in dark mode (macOS 26), measured on lossless captures over the same background without a dock, 2.5/255 mean
        // error in its light twin: what is behind bent inwards over 0.41 of the half height, up to the middle at the rim, blurred by
        // 4 points, 0.65 of its light and 0.93 of its colour, 20/255 more; a light line of one point all round. The shadow is ours.
        float v = clamp(1.0 + d / (0.41 * half_), 0.0, 1.0);
        vec2 there = place + at - n * bend * half_ * (1.4 * (1.0 - sqrt(1.0 - v * v)) + 0.12 * v);
        float lod = 1.5 /* the wallpaper is read at about a texel in a point */, sum = 0.0;
        vec3 c = vec3(0.0);
        for (int i = -2; i <= 2; i++)
            for (int j = -2; j <= 2; j++) {
                float k = exp(-float(i * i + j * j) * 9.0 / 32.0);
                c += seen(there + vec2(i, j) * 3.0, lod) * k; sum += k;
            }
        c /= sum;
        float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
        float tone = 0.65 * l + 20.0 / 255.0;
        if (names > 0.0) tone = min(tone, 0.2 + 0.28 * (tone - 0.2));   // over something light, dark enough for white names (4.5:1)
        c = clamp(vec3(tone) + 0.93 * (c - l), 0.0, 1.0);
        if (names > 0.0) c *= 1.0 - 0.35 * smoothstep(size.y - 2.0 * names, size.y - 0.4 * names, at.y);
        c = c * (1.0 - tint.a) + tint.rgb;   // less transparency, from the settings: none of it at the most
        c = mix(c, vec3(1.0), 0.21 * (1.0 - smoothstep(0.5, 1.3, -d)));
        fragColor = mix(under, vec4(c, 1.0) * bend, cover) * qt_Opacity;
        return;
    }
    if (paintedNow > 2.5) {
        // Apple's light Regular, as the menus (hang.frag): what is far around lifted towards white, 1 - 0.47 of what is
        // left; what is near kept at 0.4 of how it differs (Apple 0.15); its colour at 0.55, and 0.15 of the colour far around; a rim
        // of the glass made lighter, towards a warm white, brightest about a point in. Opaque: the glass is the picture.
        const vec3 Y = vec3(0.299, 0.587, 0.114);
        vec2 here = place + at;
        vec3 near = vec3(0.0), around = vec3(0.0);
        for (int i = -1; i <= 1; i++)
            for (int j = -1; j <= 1; j++) {
                near += seen(here + vec2(i, j) * 6.0, 3.0);
                around += seen(place + size * (0.5 + 0.45 * vec2(i, j)), 5.0);
            }
        near /= 9.0; around /= 9.0;
        bool night = paintedNow > 3.5;   // the same made dark (hang.frag darkGlass), under the cap white names need
        float l = dot(near, Y), wide = dot(around, Y), ls = dot(stainNow.rgb, Y), L = night ? max(clamp((1.0 - lift) * wide + lift * ls, 0.1 /* never past this dark: over a black window the change was too much */, 0.36) + 0.4 * (l - wide), 0.0)
                                                                 : max(1.0 - lift * (1.0 - wide), 0.78) + 0.4 * (l - wide);
        vec3 c = L + (near - l) * 0.55 + (around - wide) * 0.15 + (night ? (stainNow.rgb - ls) * lift : vec3(0.0));
        float lo = min(c.r, min(c.g, c.b)), hi = max(c.r, max(c.g, c.b));
        if (lo < 0.0) c = L + (c - L) * (L / max(L - lo, 1e-4));
        if (hi > 1.0) c = L + (c - L) * ((1.0 - L) / max(hi - L, 1e-4));
        float ring = (-d - 1.0) / 0.8, lit = max(exp(-ring * ring), 0.3 * exp(-max(-d, 0.0) / 2.5));
        c = mix(c, night ? clamp(near * 1.5 + 0.09, 0.0, 1.0) : clamp(c * 0.73 + 0.345, 0.0, 1.0), night ? 0.25 * lit : lit);
        fragColor = mix(under * (night ? 1.0 : 0.5), vec4(c, 1.0) * bend, cover) * qt_Opacity;
        return;
    }
    float film = bend * dim;
    if (names > 0.0) film += (1.0 - film) * bend * ground * smoothstep(size.y - 2.0 * names, size.y - 0.4 * names, at.y);
    film = mix(film, 1.0, tint.a);
    vec3 colour = hue.a > 0.5 ? hue.rgb : tint.rgb;
    if (paintedNow > 0.5) {
        // Apple's dark glass, flat (macOS Now Playing, measured on a light sunset: 0.5/255 mean error): the wallpaper behind
        // blurred (mip 4 over 9 taps, about 40 pt), its colour 2.25 times as strong, under 72.5 % of a grey at 32/255.
        // Wallpaper: the same, under the wallpaper's colour instead of the grey.
        vec2 here = place + at;
        vec3 sum = vec3(0.0);
        for (int i = -1; i <= 1; i++)
            for (int j = -1; j <= 1; j++) sum += seen(here + vec2(i, j) * 14.0, 4.0);
        vec3 b = sum / 9.0;
        float light = dot(b, vec3(0.2126, 0.7152, 0.0722));
        vec3 cover = vec3(32.0 / 255.0);
        if (paintedNow > 1.5) {
            vec3 own = hsl(tint.rgb);
            cover = rgb(vec3(own.x, max(own.y, 0.3), 32.0 / 255.0));   // the same grey's light, in the wallpaper's hue
        }
        colour = mix(clamp(vec3(light) + 2.25 * (b - vec3(light)), 0.0, 1.0), cover, 0.725);
    }
    vec4 plate = vec4(colour, 1.0) * film;

    plate = vec4(bend * white) + plate * (1.0 - bend * white);

    const vec2 sun = normalize(vec2(-0.55, -0.83));
    float facing = dot(n, sun), edge = u * u;
    float line = smoothstep(-1.7, -0.7, d);
    float lit = line * (0.3 + 0.7 * pow(abs(facing), 1.6) * (facing > 0.0 ? 1.0 : 0.7))   // where it faces the light, and opposite
        + 0.16 * edge * max(facing, 0.0);                                                  // and a little inside
    // Light comes in through the edge, most at the two corners that face it, and fades to the middle
    float body = bend * glow * exp(d / (0.22 * min(size.x, size.y))) * (0.55 + 0.65 * facing * facing);
    plate = vec4(body) + plate * (1.0 - body);
    float shine = rim * bend * clamp(lit, 0.0, 1.0) * 0.75;
    plate = vec4(shine) + plate * (1.0 - shine);
    plate.rgb *= 1.0 - 0.10 * bend * edge * max(-facing, 0.0);
    if (clearNow > 0.5) {
        // Under all that, in the edge, the wallpaper bent inwards: most at the rim, nothing where the edge ends, so it
        // meets the wallpaper Hyprland draws behind with no seam
        float w = 0.37 * half_, depth = -d;
        if (depth < w) {
            float v = 1.0 - clamp(depth / w, 0.0, 1.0);
            float shift = bend * (0.74 * half_ * pow(v, 1.67) + 0.56 * half_ * exp(-depth / max(0.011 * half_, 0.3)));
            vec2 there = place + at - n * shift;
            vec3 bent = seen(there, 0.0);
            // Fades out where the bend is nearly none. Over windows, over the whole edge: the middle is Hyprland's blur, of other
            // strength and colour than this picture's, and a short fade showed as a line. Not over the wallpaper: two sharp pictures would ghost
            float keep = smoothstep(0.0, mix(0.35, 1.0, behindOn), v);
            plate += vec4(bent, 1.0) * keep * (1.0 - plate.a);
        }
    }
    fragColor = mix(under, plate, cover) * qt_Opacity;
}
void main() {
#ifdef TURN
    paintedNow = paintedFrom; clearNow = clearFrom; stainNow = stainFrom;
    draw();
    vec4 last = fragColor;
    paintedNow = painted; clearNow = clearOptic; stainNow = stain;
    draw();
    fragColor = mix(last, fragColor, turn);
#else
    draw();
#endif
}
