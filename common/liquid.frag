#version 440
// Liquid glass: a plate with a round, convex edge. The light that crosses the edge bends (Snell), so what is
// behind is squeezed there; the middle is flat and only softens it. It lifts the dark and dims the
// light, by the whole of what is behind (liquid.vert), and so does its shadow. It draws what is behind itself, from a picture; where it has none, or
// where it is hollow, it is see-through, in the same tones.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/liquid.frag.qsb common/liquid.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(location = 1) in vec3 ambient;
layout(location = 2) in float busy;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float bezel;      // width of the round edge
    float thick;      // of the glass: how far the light is carried aside
    float frost;      // blur, in pixels
    float fringe;     // how far the colours part
    float rim;        // strength of the light on the edge
    float density;    // device pixels in one
    float pad;        // room around the plate, for its shadow
    float bend;       // 0 to 1: the glass takes form as it starts to bend the light
    float lift;       // how much of `veil`, over the dark
    float dim;        // how much of `tint`, over the light
    float shadow;
    float seen;       // 0 to 1: there is a picture of what is behind
    float hollow;     // 1: only the edge uses it, and the middle is see-through
    float glow;       // light that comes in through the edge
    float mirror;     // of the colours around, in the edge
    float around;     // how far from
    float names;      // the height at the bottom with text on it, which must read over the light
    float cap;        // the most light left behind it
    vec2 size;
    vec2 room;        // the size of the picture of what is behind
    vec4 place;       // where the plate is in it: x, y, width, height
    vec4 tint;        // the bar's colour. a: how solid
    vec4 veil;        // a light tone of it
};
layout(binding = 1) uniform sampler2D source;

float sdf(vec2 p, float r) {
    vec2 q = abs(p) - size * 0.5 + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
vec3 behind(vec2 at) {
    vec3 sum = vec3(0.0);
    float all = 0.0;
    vec2 scale = place.zw / size;
    float level = log2(max(1.0, frost * density * 0.3));
    for (int i = 0; i < 20; i++) {   // a spiral, over a mipmap that joins the gaps between its points
        float r = sqrt((float(i) + 0.5) / 20.0), a = float(i) * 2.39996;
        float w = exp(-2.0 * r * r);
        vec2 spot = clamp(at + frost * r * vec2(cos(a), sin(a)), vec2(0.0), size);   // not the marks under the dock
        sum += w * textureLod(source, (place.xy + spot * scale) / room, level).rgb;
        all += w;
    }
    return sum / all;
}
void main() {
    vec2 at = qt_TexCoord0 * (size + 2.0 * pad) - pad, p = at - size * 0.5;
    float d = sdf(p, radius);
    float cover = clamp(0.5 - d * density, 0.0, 1.0);
    const vec3 LUMA = vec3(0.299, 0.587, 0.114);
    float light = mix(0.2, dot(ambient, LUMA), seen);

    // The shadow: deeper over text, faint over a plain light, with some of the colour around
    float far = clamp(1.0 - (sdf(p - vec2(0.0, pad * 0.22), radius) + pad * 0.25) / pad, 0.0, 1.0);
    float shade = shadow * bend * far * far * (0.75 + 0.6 * busy) * (1.0 - 0.6 * smoothstep(0.55, 0.95, light) * (1.0 - busy));
    vec4 under = vec4(ambient * 0.12 * seen, 1.0) * clamp(shade, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = under * qt_Opacity; return; }

    const vec2 e = vec2(0.5, 0.0);
    float soft = min(max(radius, bezel), min(size.x, size.y) * 0.5);   // inside, corners under the edge's width are rounder: no crease
    vec2 n = vec2(sdf(p + e.xy, soft) - sdf(p - e.xy, soft), sdf(p + e.yx, soft) - sdf(p - e.yx, soft));
    n /= max(length(n), 0.001);

    float t = clamp(-sdf(p, soft) / bezel, 0.02, 1.0), u = 1.0 - t;
    float h = pow(1.0 - u * u * u * u, 0.25);          // the profile of the edge
    float slope = t >= 1.0 ? 0.0 : u * u * u / (h * h * h) * thick / bezel;
    float a = atan(slope), b = asin(sin(a) / 1.5);
    float most = min(size.x, size.y) * 0.48;
    float shift = bend * most * (1.0 - exp(-tan(a - b) * (h * thick + thick) / most));

    vec3 c = behind(at - n * shift);
    if (shift > 0.5)   // the flat middle has no colours to part, and costs a third
        c = vec3(behind(at - n * shift * (1.0 - fringe)).r, c.g, behind(at - n * shift * (1.0 + fringe)).b);
    float bright = mix(mix(1.0, 0.4, hollow), smoothstep(0.5, 0.9, light), seen);   // with no picture it may be light: names need it dark
    vec4 tone = vec4(mix(veil.rgb, tint.rgb, bright), bend * mix(lift, dim, bright));
    tone = vec4(mix(tone.rgb * tone.a, tint.rgb, tint.a), mix(tone.a, 1.0, tint.a));   // premultiplied
    vec4 plate = vec4(c * seen, seen) * mix(1.0, smoothstep(0.0, 0.45, u), hollow);
    plate = tone + plate * (1.0 - tone.a);

    if (names > 0.0) {   // only where it is light behind: over the dark there is nothing to see
        float wide = dot(textureLod(source, (place.xy + at * place.zw / size) / room, 5.0).rgb, LUMA) * seen;
        float over = mix(wide, dot(tint.rgb, LUMA), tone.a), veiled = clamp((over - cap) / max(over - dot(tint.rgb, LUMA), 0.02), 0.0, 1.0);
        plate.rgb = mix(plate.rgb, tint.rgb * plate.a, veiled * smoothstep(size.y - 2.5 * names, size.y - 0.5 * names, at.y));
    }

    const vec2 sun = normalize(vec2(-0.55, -0.83));
    float facing = dot(n, sun), edge = u * u;
    float line = smoothstep(-1.7, -0.7, d);
    float lit = line * (0.3 + 0.7 * pow(abs(facing), 1.6) * (facing > 0.0 ? 1.0 : 0.7))   // where it faces the light, and opposite
        + 0.16 * edge * max(facing, 0.0);                                                  // and a little inside
    // Light comes in through the edge, most at the two corners that face it, and fades to the middle
    float inward = exp(d / (0.22 * min(size.x, size.y))), turned = facing * facing;
    float body = bend * glow * inward * (0.55 + 0.65 * turned);
    plate = vec4(body) + plate * (1.0 - body);
    plate.rgb *= 1.0 - 0.5 * body * bright;   // over the light, the volume is in the shade
    // and the edge reflects what is around the glass, the nearest most
    vec3 near = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec2 spot = (place.xy + (at + n * (-d + around * (float(i) + 0.5) / 4.0)) * place.zw / size) / room;
        near += textureLod(source, clamp(spot, vec2(0.0), vec2(1.0)), 3.5).rgb * (0.4 - 0.1 * float(i));
    }
    near = mix(veil.rgb * 0.25, max(mix(vec3(dot(near, LUMA)), near, 1.6), 0.0), seen);   // with no picture, the bar's colour
    plate.rgb += near * mirror * bend * (0.25 + 0.75 * turned) * u * u * (1.0 - clamp(plate.rgb, 0.0, 1.0));
    float shine = rim * bend * clamp(lit, 0.0, 1.0) * 0.75;
    plate = vec4(shine) + plate * (1.0 - shine);
    plate.rgb *= 1.0 - 0.10 * bend * edge * max(-facing, 0.0);
    fragColor = mix(under, plate, cover) * qt_Opacity;
}
