#version 440
// The tiles of the control centre that are off, and its power bar (modules/menus/TileGlass.qml): what is behind the menu, as blurred as its glass, with more
// light and colour. One light falls on all of them, from the first corner: over a window of one tone the glass alone looks like
// flat paint. White laid over the glass turned it grey. It reads the small pictures the glass already has (HangGlass).
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/tile.frag.qsb common/tile.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float density;    // device pixels in one
    float corner;
    float hot;        // 0 to 1: the pointer is on it
    float pale;       // 1: the light glass, with dark text. Between, while the material changes
    float night;      // 1: Dark, calmer
    float come;       // another wallpaper: how far it has come over the one before
    float shown;      // 0 to 1: the picture of the screen came
    float joined;     // 1: by the bar only the wallpaper, as the glass, for `blend` pixels
    float blend;
    vec2 size;
    vec2 place;       // on the screen
    vec4 whole;       // the box of all of them there, on the screen
    vec3 far;         // how far from the bar a point of the screen is: the start, and what x and y add
    vec4 wall;        // from the screen to the picture of the wallpaper: offset and scale
    vec4 wallBefore;
    vec4 view;        // the same, to the picture of the screen
    vec4 tint;        // the colour of the bar, premultiplied. a: how solid the glass is
    vec4 stain;       // the wallpaper's colour, with its material, for over the windows too
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D screenshot;
layout(binding = 3) uniform sampler2D before;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

const float TINT = 0.6;
vec3 paper(vec2 p, float level) {
    vec3 c = textureLod(source, clamp(wall.xy + p * wall.zw, 0.0, 1.0), level).rgb;
    if (come < 1.0) c = mix(textureLod(before, clamp(wallBefore.xy + p * wallBefore.zw, 0.0, 1.0), level).rgb, c, come);
    return c;
}
vec3 behind(vec2 p, float s) {
    vec3 c = vec3(0.0);
    if (s < 1.0) c = paper(p, 3.6) * (1.0 - s);
    if (s > 0.0) c += textureLod(screenshot, clamp(view.xy + p * view.zw, 0.0, 1.0), 3.6).rgb * s;
    return c;
}
vec3 at(vec3 c, float light) {   // the same colour with this light; past black or white it keeps its hue
    vec3 o = c + (light - dot(c, LUMA));
    float hi = max(o.r, max(o.g, o.b)), lo = min(o.r, min(o.g, o.b));
    if (hi > 1.0) o = light + (o - light) * (1.0 - light) / (hi - light);
    if (lo < 0.0) o = light + (o - light) * light / (light - lo);
    return o;
}
float lamp(float base, float glass, float fall, float most) {
    return mix(min(base * 1.35, most), max(base * 0.82, min(base, glass + 0.07)), fall);
}
void main() {
    vec2 p = qt_TexCoord0 * size, q = abs(p - 0.5 * size) - 0.5 * size + corner;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
    float cover = clamp(0.5 - d * density, 0.0, 1.0);
    vec2 o = place + p;
    float s = shown * mix(1.0, smoothstep(0.0, blend, far.x + dot(far.yz, o)), joined);
    const float r = 9.0;
    vec3 c = 0.25 * (behind(o + vec2(-r, -0.4 * r), s) + behind(o + vec2(0.4 * r, -r), s)
                   + behind(o + vec2(r, 0.4 * r), s) + behind(o + vec2(-0.4 * r, r), s));
    c = c * (1.0 - tint.a) + tint.rgb;
    float light = dot(c, LUMA);
    vec3 grey = vec3(light);
    // Over a window with no colour of its own (a white page), some of the wallpaper's: a grey tile looks dead.
    // From one place, or the bar could be of another colour than the tiles
    vec3 more = vec3(0.0);
    if (s > 0.0) {
        vec3 w = paper(whole.xy + 0.25 * whole.zw, 5.0);
        float has = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
        more = (w - dot(w, LUMA)) * s * TINT * (1.0 - smoothstep(0.0, 0.25, has));
    }
    // The one light: it loses strength on the way to the far corner, and stays above the glass there
    vec2 away = (o - whole.xy) / whole.zw;
    float fall = pow(clamp(length(away) * 0.9, 0.0, 1.0), 0.8);
    float calm = mix(1.0, 0.7, s);   // under a detached menu the colour is less strong: with all of it a pink wallpaper glows
    vec3 lit = at(clamp(mix(grey, c, 1.35 * calm), 0.0, 1.0) + (more + (stain.rgb - dot(stain.rgb, LUMA)) * 0.5) * calm, lamp(clamp(0.2 + 0.55 * light, 0.21, 0.43), light, fall, 0.43) + 0.04 * hot);
    if (night > 0.0) lit = mix(lit, at(mix(grey, c, 0.8) + 0.5 * more, lamp(clamp(0.17 + 0.2 * light, 0.2, 0.32), light, fall, 0.36) + 0.04 * hot), night);
    if (pale > 0.0) {
        // Lighter than the glass, or over a white page, where it is almost white, darker: all the tiles the same way
        vec2 e = 0.25 * whole.zw, m = whole.xy + 2.0 * e;
        float wide = 0.25 * dot(behind(m - e, shown) + behind(m + e, shown) + behind(m + vec2(e.x, -e.y), shown) + behind(m + vec2(-e.x, e.y), shown), LUMA);
        wide = wide * (1.0 - tint.a) + dot(tint.rgb, LUMA);
        float over = smoothstep(0.82, 0.84, wide), face = 1.0 - 0.75 * (1.0 - wide);   // the light of the glass (hang.frag)
        lit = mix(lit, at(mix(grey, c, 0.6) + 0.5 * more, mix(mix(0.965, 0.915, fall), face - mix(0.08, 0.13, fall), over) - 0.05 * hot), pale);
    }
    c = lit;
    fragColor = vec4(c, 1.0) * (cover * qt_Opacity);
}
