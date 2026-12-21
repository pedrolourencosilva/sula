#version 440
// The thick glass of the right click menus (bar/ContextMenu.qml). What is behind arrives soft, bends at the round edge,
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
    float optic;   // trial (Options.liquidOptic): 3 Apple's dark Regular (R4), 4 the same with a softer rim; else this glass
    float cap;     // Theme.liquidCap: the most light left behind the white text
};
layout(binding = 1) uniform sampler2D behind;
float sdf(vec2 p, float r) {
    vec2 q = abs(p) - size * 0.5 + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
void main() {
    vec2 at = qt_TexCoord0 * (size + 2.0 * pad) - pad, p = at - size * 0.5;
    float d = sdf(p, radius);
    float cover = clamp(0.5 - d, 0.0, 1.0);
    float wide = clamp(1.0 - (sdf(p - vec2(0.0, 12.0), radius) + 8.0) / pad, 0.0, 1.0);
    float near = clamp(1.0 - (sdf(p - vec2(0.0, 3.0), radius) + 2.0) / 9.0, 0.0, 1.0);
    vec4 under = vec4(0.0, 0.0, 0.0, 0.34 * wide * wide + 0.22 * near * near);
    if (cover <= 0.0) { fragColor = under * qt_Opacity; return; }

    const vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(sdf(p + e.xy, radius) - sdf(p - e.xy, radius), sdf(p + e.yx, radius) - sdf(p - e.yx, radius));
    n /= max(length(n), 0.001);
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
