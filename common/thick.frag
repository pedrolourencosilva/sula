#version 440
// The thick glass of the right click menus (modules/menus/ContextMenu.qml). What is behind arrives soft, bends at the round edge,
// keeps its colour, and is only dimmed as far as the white text needs. It draws its own shadow, in `pad` around the box.
// Rebuild: /usr/lib/qt6/bin/qsb --qt6 -o common/thick.frag.qsb common/thick.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float pad;
    vec2 size;
    vec2 origin;   // of the box, in what is behind
    vec2 whole;    // size of what is behind
    float through; // of the liquid: 0 solid, 1 all glass
    vec4 tint;     // of the colour, as BarTone.popup
    float optic;   // Options.liquidOptic: 3 Apple's dark Regular, 4 the same with a softer rim, 5 the light Regular, 6 and 7 the same made dark; else this glass
    float cap;     // Theme.liquidCap: the most light left behind the white text
    vec4 stain;    // dark: what it goes to, black or the wallpaper's colour ("tinted")
    float lift;    // light: how much of the dark behind it keeps (Options.lightLift; Apple 0.47)
    vec3 shade;    // its shadow (Theme, low): strength, reach, drop
    vec3 contact;  // and the short one at its edge
};
layout(binding = 1) uniform sampler2D behind;
float sdf(vec2 p, float r) {
    vec2 q = abs(p) - size * 0.5 + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
// The edge of the Wallpaper material: its colour made lighter, held so that a strong one (red, teal) does not glow as neon
vec3 edgeOf(vec3 c) {
    c = clamp(c * 4.0, 0.0, 1.0);
    float most = max(c.r, max(c.g, c.b)), least = min(c.r, min(c.g, c.b));
    c = most - (most - c) * min(1.0, 0.53 * most / max(most - least, 1e-4));
    return c * min(1.0, 0.51 / max(dot(c, vec3(0.299, 0.587, 0.114)), 1e-4));
}
// As hang.frag. No lighter than the dimmed text (white at 0.75) can be read over, 4.5:1: past that it gets darker with its colour kept, and
// nothing changes under it. The light is the one that contrast is measured with, which a strong blue or green has less or more of than it looks.
vec3 readable(vec3 c) {
    const vec3 Y = vec3(0.2126, 0.7152, 0.0722);
    if (dot(c * c, Y) < 0.095) return c;   // most of it: no powers to work out
    float light = dot(pow(max(c, 0.0), vec3(2.2)), Y), knee = 0.095, most = 0.103;
    return light < knee ? c : c * pow((knee + (most - knee) * (1.0 - exp((knee - light) / (most - knee)))) / light, 1.0 / 2.2);
}
void main() {
    vec2 at = qt_TexCoord0 * (size + 2.0 * pad) - pad, p = at - size * 0.5;
    float d = sdf(p, radius);
    float cover = clamp(0.5 - d, 0.0, 1.0);
    float wide = clamp(1.0 - (sdf(p - vec2(0.0, shade.z), radius) + shade.z) / (shade.y + shade.z), 0.0, 1.0);
    float near = clamp(1.0 - (sdf(p - vec2(0.0, contact.z), radius) + contact.z) / (contact.y + contact.z), 0.0, 1.0);
    vec4 under = vec4(0.0, 0.0, 0.0, 1.0 - (1.0 - shade.x * wide * wide) * (1.0 - contact.x * near * near));
    float wide_ = wide;
    if (optic > 4.5) under = vec4(0.0, 0.0, 0.0, 0.2 * wide * wide);
    under *= 1.0 - smoothstep(0.0, pad, d);   // gone by the edge of the window, so it never ends in a line (the dock names)
    if (cover <= 0.0) { fragColor = under * qt_Opacity; return; }

    const vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(sdf(p + e.xy, radius) - sdf(p - e.xy, radius), sdf(p + e.yx, radius) - sdf(p - e.yx, radius));
    n /= max(length(n), 0.001);
    if (optic > 4.5) {
        // Apple's light Regular, as hang.frag: what is far around lifted towards white, 1 - 0.47 of what is left; what is
        // near kept at 0.4 of how it differs (Apple 0.15; more here, to see more of it); its colour at 0.55, and 0.15 of the colour
        // far around; a rim of the glass made lighter, towards a warm white.
        const vec3 Y = vec3(0.299, 0.587, 0.114);
        float depth = -d, w = 13.0, t = clamp(depth / w, 0.0, 1.0), v = 1.0 - t;
        float shift = depth < w ? 5.0 * pow(v, 1.67) + 2.5 * exp(-depth / 1.6) : 0.0;
        vec3 b = texture(behind, (origin + at - n * shift) / whole).rgb;
        vec3 around = vec3(0.0);   // nine reads over the box
        for (int i = -1; i <= 1; i++)
            for (int j = -1; j <= 1; j++) around += texture(behind, (origin + size * (0.5 + 0.4 * vec2(i, j))) / whole).rgb;
        around /= 9.0;
        bool night = optic > 5.5;   // the same made dark (hang.frag darkGlass)
        float l = dot(b, Y), wide = dot(around, Y), ls = dot(stain.rgb, Y), L = night ? max(clamp((1.0 - lift) * wide + lift * ls, 0.1 /* never past this dark: over a black window the change was too much */, cap) + 0.4 * (l - wide), 0.0)
                                                              : max(1.0 - lift * (1.0 - wide), 0.78) + 0.4 * (l - wide);
        float hue = night && optic < 6.5 ? 0.21 : 1.0;   // the dark keeps less of the colour (hang.frag darkGlass)
        vec3 c = L + ((b - l) * 0.55 + (around - wide) * 0.15) * hue + (night ? (stain.rgb - ls) * lift : vec3(0.0));
        float lo = min(c.r, min(c.g, c.b)), hi = max(c.r, max(c.g, c.b));
        if (lo < 0.0) c = L + (c - L) * (L / max(L - lo, 1e-4));
        if (hi > 1.0) c = L + (c - L) * ((1.0 - L) / max(hi - L, 1e-4));
        c = mix(night ? (optic > 6.5 ? stain.rgb : vec3(0.110, 0.133, 0.149)) : vec3(0.957, 0.965, 0.969), c, through);   // paper or darkPopup
        // Apple's is brightest about a point in from the edge, and fades in two more (measured over grey and the flower)
        float ring = (-d - 1.0) / 0.8, lit = max(exp(-ring * ring), 0.3 * exp(-max(-d, 0.0) / 2.5));
        // tinted: the wallpaper's colour made lighter, not white
        if (optic > 6.5) c = mix(c, edgeOf(stain.rgb), max(0.36 * exp(-ring * ring), 0.21 * exp(-max(-d, 0.0) / 7.0)));
        else c = mix(c, clamp(night ? c + 0.3 : c * 0.73 + 0.345, 0.0, 1.0), night ? 0.45 * lit : lit);   // dark: about half as strong, the glass itself made lighter
        fragColor = mix(night ? under : vec4(0.0, 0.0, 0.0, 0.2 * wide_ * wide_), vec4(c, 1.0), cover) * qt_Opacity;   // Apple's shadow here is wide and faint
        return;
    }
    if (optic > 2.5) {
        // R4, as hang.frag: a slight bend of the soft picture at the edge; what is behind darkened by 1 - 0.55 of its light,
        // and no more than the text needs, with its colour kept; a rim of that colour made lighter.
        float depth = -d, w = 13.0, t = clamp(depth / w, 0.0, 1.0), v = 1.0 - t;
        float shift = depth < w ? 7.0 * pow(v, 1.67) + 3.5 * exp(-depth / 1.6) : 0.0;
        vec3 b = texture(behind, (origin + at - n * shift) / whole).rgb;
        float light = dot(b, vec3(0.2126, 0.7152, 0.0722)), knee = 0.6 * cap;
        float kept = light < knee ? light : knee + (cap - knee) * (1.0 - exp((knee - light) / (cap - knee)));
        kept = min(kept, light * (1.0 - 0.55 * light));
        vec3 c = light > 0.0 ? b * (kept / light) : b;
        c = mix(tint.rgb, c, through);
        c = readable(c);
        float facing = abs(dot(n, normalize(vec2(-0.6, -0.8))));
        float a = (optic > 3.5 ? 0.45 : 0.9) * exp(-max(-d, 0.0) / 1.2) * (0.55 + 0.45 * facing * facing);
        c = mix(c, clamp(b * 1.5 + 0.09, 0.0, 1.0), a);
        fragColor = mix(under, vec4(c, 1.0), cover) * qt_Opacity;
        return;
    }
    float u = 1.0 - clamp(-d / 18.0, 0.0, 1.0);
    vec2 bend = -n * u * u * u * 26.0 * through;
    vec3 c;
    c.r = texture(behind, (origin + at + bend * 1.08) / whole).r;
    c.g = texture(behind, (origin + at + bend) / whole).g;
    c.b = texture(behind, (origin + at + bend * 0.92) / whole).b;
    float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = clamp(mix(vec3(lum), c, 1.45), 0.0, 1.0);                       // keeps its colour
    float k = clamp(1.0 - 0.30 / max(lum, 0.001), 0.0, 1.0);             // only as dark as the text needs
    c = mix(c, tint.rgb, mix(1.0, max(k, 0.16), through));
    c += 0.035 * (1.0 - at.y / size.y);                                  // light from above
    const vec2 sun = normalize(vec2(-0.45, -0.89));
    float facing = dot(n, sun), line = smoothstep(-1.6, -0.4, d);
    c += line * (0.10 + 0.45 * pow(max(facing, 0.0), 2.0) + 0.16 * pow(max(-facing, 0.0), 2.0));
    c += 0.07 * u * u * u * max(facing, 0.0);
    fragColor = mix(under, vec4(c, 1.0), cover) * qt_Opacity;
}
