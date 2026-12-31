#version 440
// A bar of glass inside a menu that hangs from the bar (modules/menus/InlayGlass.qml): what is behind the menu, less blurred than its
// glass and bent at the edge, and only a little lighter. It reads the small pictures the glass already has (HangGlass).
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/inlay.frag.qsb common/inlay.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float density;
    float corner;
    float pale;       // 1: the light glass, with dark text
    float shown;      // 0 to 1: the picture of the screen came
    float joined;     // 1: by the bar only the wallpaper, as the glass, for `blend` pixels
    float blend;
    float dark;       // 1: the dark glass, which keeps little of the colour
    vec2 size;
    vec2 place;       // on the screen
    vec3 far;         // how far from the bar a point of the screen is: the start, and what x and y add
    vec4 wall;        // from the screen to the picture of the wallpaper: offset and scale
    vec4 view;        // the same, to the picture of the screen
    vec4 tint;        // the colour of the bar, premultiplied. a: how solid the glass is
    vec4 stain;       // the wallpaper's colour, with its material
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D screenshot;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
vec3 behind(vec2 p, float s, float level) {
    vec3 c = vec3(0.0);
    if (s < 1.0) c = textureLod(source, clamp(wall.xy + p * wall.zw, 0.0, 1.0), level).rgb * (1.0 - s);
    if (s > 0.0) c += textureLod(screenshot, clamp(view.xy + p * view.zw, 0.0, 1.0), level).rgb * s;
    return c;
}
vec3 at(vec3 c, float light) {   // the same colour with this light; past black or white it keeps its hue
    vec3 o = c + (light - dot(c, LUMA));
    float hi = max(o.r, max(o.g, o.b)), lo = min(o.r, min(o.g, o.b));
    if (hi > 1.0) o = light + (o - light) * (1.0 - light) / (hi - light);
    if (lo < 0.0) o = light + (o - light) * light / (light - lo);
    return o;
}
float box(vec2 p) {
    vec2 q = abs(p - 0.5 * size) - 0.5 * size + corner;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
}
void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = box(p), cover = clamp(0.5 - d * density, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 o = place + p;
    float s = shown * mix(1.0, smoothstep(0.0, blend, far.x + dot(far.yz, o)), joined);
    float u = 1.0 - clamp(-d / 9.0, 0.0, 1.0);
    if (u > 0.0) {
        const vec2 e = vec2(0.5, 0.0);
        vec2 n = vec2(box(p + e.xy) - box(p - e.xy), box(p + e.yx) - box(p - e.yx));
        o -= n / max(length(n), 0.001) * 16.0 * u * u;
    }
    const float r = 6.0;
    vec3 c = 0.25 * (behind(o + vec2(-r, -0.4 * r), s, 3.0) + behind(o + vec2(0.4 * r, -r), s, 3.0)
                   + behind(o + vec2(r, 0.4 * r), s, 3.0) + behind(o + vec2(-0.4 * r, r), s, 3.0));
    c = c * (1.0 - tint.a) + tint.rgb;
    float light = dot(c, LUMA), deep = 0.20 + 0.17 * (1.0 - exp(-light / 0.35));   // never lighter than the small text can be read over
    deep *= 1.0 - 0.3 * dark;
    vec3 glass = at(mix(vec3(light), c, mix(0.85, 0.2, dark)) + (stain.rgb - dot(stain.rgb, LUMA)) * 0.5, mix(deep, 0.93, pale));
    float ring = (-d - 1.0) / 0.9;
    glass += (1.0 - glass) * mix(0.06, 0.35, pale) * exp(-ring * ring);
    fragColor = vec4(glass, 1.0) * (cover * qt_Opacity);
}
