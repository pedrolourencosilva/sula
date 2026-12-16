#version 440
// The liquid glass (liquid.frag) of the bar and what hangs from it, in one shape: the bar is the half above y = 0, and
// each piece a box that comes out of it with round joins. Every window draws its part. Next to the bar it shows the
// wallpaper, as the bar does, and further down, little by little, the windows behind: there is no seam. Both come from
// small pictures, which it blurs and, in the round edge, bends: Hyprland's blur is off under it, as it costs more.
// The tone follows the light behind, point by point: next to nothing over the dark, and over the light what the text needs.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/hang.frag.qsb common/hang.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float density;    // device pixels in one
    float bezel;      // width of the round edge
    float depth;      // how thick the glass is, for that width
    float frost;
    float fringe;
    float rim;
    float mirror;
    float around;
    float blend;      // how far down the wallpaper gives way to the windows
    float seen;       // 0 to 1: the picture of the wallpaper came
    float shown;      // 0 to 1: and that of the screen
    float cap;        // the most light left behind the text
    float lift;       // how much of `haze`, over the dark
    vec2 size;
    vec2 origin;      // of this item, from the left of the screen and the bottom of the bar
    vec4 wall;        // from there to the picture: offset and scale
    vec4 view;        // the same, to the picture of the screen
    vec4 tint;        // the bar's colour. a: how solid
    vec4 haze;        // a light tone of it
    vec4 piece0;      // what hangs: left, right, bottom, radius of its corners. None with a radius under 0
    vec4 piece1;
    vec4 piece2;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D screenshot;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float one(vec2 p, vec4 g, float least) {   // the bar and a piece; inside, corners under `least` are rounder: no crease
    float r = min(max(g.w, least), 0.5 * (g.y - g.x));
    vec2 q = vec2(abs(p.x - 0.5 * (g.x + g.y)) - 0.5 * (g.y - g.x), p.y - g.z) + r;
    float box = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    vec2 u = max(g.w - vec2(p.y, box), 0.0);
    return max(g.w, min(p.y, box)) - length(u);
}
float sdf(vec2 p, float least) {
    float d = p.y;
    if (piece0.w >= 0.0) d = min(d, one(p, piece0, least));
    if (piece1.w >= 0.0) d = min(d, one(p, piece1, least));
    if (piece2.w >= 0.0) d = min(d, one(p, piece2, least));
    return d;
}
vec3 paper(vec2 p, float level) { return textureLod(source, clamp(wall.xy + p * wall.zw, 0.0, 1.0), level).rgb; }
vec3 desk(vec2 p, float level) { return textureLod(screenshot, clamp(view.xy + p * view.zw, 0.0, 1.0), level).rgb; }
vec3 both(vec2 p, float level, float s) {
    if (s <= 0.0) return paper(p, level);
    if (s >= 1.0) return desk(p, level);
    return mix(paper(p, level), desk(p, level), s);
}
vec3 blurred(vec2 p, float s) {   // what is behind, far out of focus: a coarse mipmap, with its squares smoothed away
    const float o = 13.0;
    return 0.25 * (both(p + vec2(-o, -o * 0.4), 4.3, s) + both(p + vec2(o * 0.4, -o), 4.3, s)
                 + both(p + vec2(o, o * 0.4), 4.3, s) + both(p + vec2(-o * 0.4, o), 4.3, s));
}
vec3 bent(vec2 p, vec2 shift, float s) {   // what the edge bends, with its colours a little apart
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 5; i++) {
        float r = frost * sqrt((float(i) + 0.5) / 5.0), a = float(i) * 2.39996;
        vec2 at = p + r * vec2(cos(a), sin(a));
        vec3 near = both(at - shift * (1.0 - fringe), 1.0, s), far = both(at - shift * (1.0 + fringe), 1.0, s);
        sum += vec3(near.r, 0.5 * (near.g + far.g), far.b);
    }
    return sum / 5.0;
}
void main() {
    vec2 p = qt_TexCoord0 * size + origin;
    float d = sdf(p, 0.0);
    float cover = clamp(0.5 - d * density, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    float s = shown * smoothstep(0.0, blend, p.y);
    vec3 soft = blurred(p, s);
    soft = mix(soft, haze.rgb, lift * (1.0 - smoothstep(0.1, 0.4, dot(soft, LUMA))));
    float light = dot(soft, LUMA), dark = dot(tint.rgb, LUMA);
    float knee = 0.6 * cap, kept = light < knee ? light : knee + (cap - knee) * (1.0 - exp((knee - light) / (cap - knee)));
    float veil = clamp((light - kept) / max(light - 0.6 * dark, 0.02), 0.0, 1.0);
    veil = mix(veil, 1.0, tint.a);
    vec4 plate = vec4(mix(soft, tint.rgb, veil), 1.0);
    float inside = sdf(p, bezel);
    if (inside < -bezel) { fragColor = plate * (cover * qt_Opacity); return; }   // most of it

    const vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(sdf(p + e.xy, bezel) - sdf(p - e.xy, bezel), sdf(p + e.yx, bezel) - sdf(p - e.yx, bezel));
    n /= max(length(n), 0.001);
    float t = clamp(-inside / bezel, 0.02, 1.0), u = 1.0 - t, thick = bezel * depth;
    float h = pow(1.0 - u * u * u * u, 0.25);
    float a = atan(t >= 1.0 ? 0.0 : u * u * u / (h * h * h) * thick / bezel), b = asin(sin(a) / 1.5);
    float most = bezel * 2.5;
    float shift = most * (1.0 - exp(-tan(a - b) * (h * thick + thick) / most));
    vec3 c = bent(p, n * shift, s);

    float clear = smoothstep(0.0, 0.8, u) * seen, glare = smoothstep(0.3, 0.8, light);   // over the light the edge stays with the middle
    plate = mix(plate, vec4(mix(mix(c, haze.rgb, lift * (1.0 - smoothstep(0.1, 0.4, light))), tint.rgb, veil * (1.0 - 0.25 * clear * (1.0 - glare))), 1.0), clear);   // the same tone as the middle

    const vec2 sun = normalize(vec2(-0.55, -0.83));
    float facing = dot(n, sun), turned = facing * facing, edge = u * u;
    vec3 near = both(p + n * (around * 0.2 - d), 3.0, s) * 0.6 + both(p + n * (around * 0.7 - d), 3.0, s) * 0.4;
    near = max(mix(vec3(dot(near, LUMA)), near, 1.6), 0.0);
    plate.rgb += near * mirror * (1.0 - 0.7 * glare) * seen * (0.25 + 0.75 * turned) * edge * (1.0 - clamp(plate.rgb, 0.0, 1.0));
    float lit = smoothstep(-1.7, -0.7, d) * (0.3 + 0.7 * pow(abs(facing), 1.6) * (facing > 0.0 ? 1.0 : 0.7));
    float shine = rim * clamp(lit, 0.0, 1.0) * 0.75;
    plate = vec4(shine) + plate * (1.0 - shine);
    fragColor = plate * (cover * qt_Opacity);
}
