#version 440
// The clear glass of the dock and the window switcher (bar/AppGlass.qml): what is behind it shows through, sharp and live.
// Only a little of the bar's colour, the light on its round edge, and its shadow. The edge bends what is behind, from a
// picture of it: where the bending ends the picture is the same as the real thing, so the two join with no seam.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/liquid.frag.qsb common/liquid.frag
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
    float seen;       // 0 to 1: there is a picture of what is behind
    float thick;      // of the glass: how far the light is carried aside
    float fringe;     // how far the colours part
    vec2 size;
    vec2 room;        // the size of the picture
    vec4 place;       // where the plate is in it: x, y, width, height
    vec4 tint;        // the bar's colour. a: how solid
};
layout(binding = 1) uniform sampler2D source;

float sdf(vec2 p, float r) {
    vec2 q = abs(p) - size * 0.5 + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
vec3 behind(vec2 at) {
    return textureLod(source, (place.xy + clamp(at, vec2(0.0), size) * place.zw / size) / room, 0.0).rgb;
}
void main() {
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

    float film = bend * dim;
    if (names > 0.0) film += (1.0 - film) * bend * ground * smoothstep(size.y - 2.0 * names, size.y - 0.4 * names, at.y);
    film = mix(film, 1.0, tint.a);
    vec4 plate = vec4(tint.rgb, 1.0) * film;
    float there = seen * smoothstep(0.0, 0.2, u);
    if (there > 0.0) {
        float h = pow(1.0 - min(u, 0.98) * u * u * u, 0.25);   // the profile of the edge
        float a = atan(u * u * u / (h * h * h) * thick / bezel), b = asin(sin(a) / 1.5);
        float most = min(size.x, size.y) * 0.48;
        float shift = bend * most * (1.0 - exp(-tan(a - b) * (h * thick + thick) / most));
        vec3 c = vec3(behind(at - n * shift * (1.0 - fringe)).r, behind(at - n * shift).g, behind(at - n * shift * (1.0 + fringe)).b);
        plate += vec4(c, 1.0) * there * (1.0 - plate.a);
    }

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
    fragColor = mix(under, plate, cover) * qt_Opacity;
}
