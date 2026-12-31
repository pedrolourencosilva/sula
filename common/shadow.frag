#version 440
// The shadow of the glass that hangs from the bar. Only outside it, as the glass is see-through,
// and nothing at the top, where it meets the bar. Worked out from the shape, with no blur.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/shadow.frag.qsb common/shadow.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(location = 1) in float level;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float strength;
    float reach;    // how far it goes
    float drop;     // how much lower than the glass it is
    float topRoom;
    float separate;
    float radius;   // of the corners of the glass
    vec2 size;
    vec2 glass;     // width and height; it is centred, at the top
    float follows;  // 0 to 1: there is a picture of what is behind, and it goes by it
    vec4 view;      // from this item to that picture: offset and scale
    float contact;  // the short shadow at the edge: how strong, how far, how much lower
    float contactReach;
    float contactDrop;
    float turned;   // 1: the bar stands at a side (Place.picture)
    vec2 fall;      // which way is down
    float slabs;    // how many plates the glass is cut into (hang.frag), 0 for one whole piece
    vec4 slab0;
    vec4 slab1;
    vec4 slab2;
    vec4 slab3;
    vec4 slab4;
    vec4 slab5;
};

// Distance to the edge of the glass, negative inside. It goes on above the top.
float plate(vec2 p, vec4 g) {
    vec2 low = vec2(g.x, g.z), high = vec2(g.y, min(g.w, glass.y)), wide = 0.5 * (high - low);
    float gone = 1e4 * step(min(wide.x, wide.y), 0.5);   // no `if` on what moves: see `paper` in hang.frag
    wide = max(wide, 0.5);
    float r = min(radius, min(wide.x, wide.y));
    vec2 q = abs(p - 0.5 * (low + high)) - wide + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r + gone;
}
float edge(vec2 p) {
    if (separate > 0.0 && slabs > 0.0) {
        float d = plate(p, slab0);
        if (slabs > 0.5) d = min(d, plate(p, slab1));
        if (slabs > 1.5) d = min(d, plate(p, slab2));
        if (slabs > 2.5) d = min(d, plate(p, slab3));
        if (slabs > 3.5) d = min(d, plate(p, slab4));
        if (slabs > 4.5) d = min(d, plate(p, slab5));
        return d;
    }
    vec2 q = vec2(abs(p.x) - glass.x / 2.0, p.y - glass.y);
    if (separate > 0.0) q.y = abs(p.y - glass.y / 2.0) - glass.y / 2.0;
    q += radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

// How dark a shadow that goes `far` from a shape `drop` lower is here, before its strength.
float shade(vec2 p, float drop, float far) {
    float fade = clamp(1.0 - (edge(p - fall * drop) + drop) / far, 0.0, 1.0);
    return fade * fade;
}

void main() {
    vec2 p = qt_TexCoord0 * size - vec2(size.x / 2.0, topRoom);
    float off = edge(p);
    if (off <= -0.5) { fragColor = vec4(0.0); return; }   // under the glass, most of it: not seen
    // The window starts at the bar's edge, so the shadow cannot go on above it: it would stop
    // there in a straight line. It gets shorter towards that edge instead, down to nothing, and
    // its outer edge bends round the corner of the glass.
    float down = clamp((p.y + topRoom) / (reach + drop), 0.0, 1.0);
    float grown = 1.0 - (1.0 - down) * (1.0 - down);
    float wide = strength * shade(p, drop, mix(1.0, reach + drop, grown));
    float near = contact * shade(p, contactDrop, mix(1.0, contactReach + contactDrop, grown));
    float outside = smoothstep(-0.5, 0.5, off);
    fragColor = vec4(0.0, 0.0, 0.0, level * (1.0 - (1.0 - wide) * (1.0 - near)) * outside * qt_Opacity);
}
