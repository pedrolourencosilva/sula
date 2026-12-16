#version 440
// Liquid glass: a plate with a round, convex edge. The light that crosses the edge bends (Snell), so what is
// behind is squeezed there; the middle is flat and only softens it. Opaque: it draws what is behind itself.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/liquid.frag.qsb common/liquid.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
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
    vec2 size;
    vec2 room;        // the size of the picture of what is behind
    vec4 place;       // where the plate is in it: x, y, width, height
    vec4 tint;        // a: how much
};
layout(binding = 1) uniform sampler2D source;

float sdf(vec2 p) {
    vec2 q = abs(p) - size * 0.5 + radius;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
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
    vec2 at = qt_TexCoord0 * size, p = at - size * 0.5;
    float d = sdf(p);
    float cover = clamp(0.5 - d * 1.5, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    const vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(sdf(p + e.xy) - sdf(p - e.xy), sdf(p + e.yx) - sdf(p - e.yx));
    n /= max(length(n), 0.001);

    float t = clamp(-d / bezel, 0.02, 1.0), u = 1.0 - t;
    float h = pow(1.0 - u * u * u * u, 0.25);          // the profile of the edge
    float slope = t >= 1.0 ? 0.0 : u * u * u / (h * h * h) * thick / bezel;
    float a = atan(slope), b = asin(sin(a) / 1.5);
    float shift = min(tan(a - b) * (h * thick + thick), min(size.x, size.y) * 0.48);

    vec3 c = behind(at - n * shift);
    if (shift > 0.5)   // the flat middle has no colours to part, and costs a third
        c = vec3(behind(at - n * shift * (1.0 - fringe)).r, c.g, behind(at - n * shift * (1.0 + fringe)).b);
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(vec3(l), c, 1.25);
    c = mix(c, tint.rgb, tint.a);

    const vec2 sun = normalize(vec2(-0.55, -0.83));
    float facing = dot(n, sun);
    float line = smoothstep(-1.7, -0.7, d);
    c += rim * line * (0.18 + 0.82 * pow(abs(facing), 1.6) * (facing > 0.0 ? 1.0 : 0.65));   // lit where it faces the light, and opposite
    c += rim * 0.10 * u * u * max(facing, 0.0);          // and a little inside
    c -= 0.07 * u * u * max(-facing, 0.0);
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * cover * qt_Opacity;
}
