#version 440
// Any icon in a single colour: its light parts are kept, its dark parts become holes.
// An icon that is already a single shade keeps its whole shape, even if dark.
// What is left grows to fill the space, up to a point.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/mono.frag.qsb common/mono.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pixel;   // size of a pixel, from 0 to 1
    vec4 color;
};
layout(binding = 1) uniform sampler2D source;

const int GRID = 24;
float darkest = 1.0, lightest = 0.0;

float lightness(vec4 c) {   // c is premultiplied
    return dot(c.rgb / max(c.a, 0.001), vec3(0.299, 0.587, 0.114));
}
float shape(vec2 at) {
    vec4 c = texture(source, at);
    float range = lightest - darkest;
    return c.a * (range < 0.25 ? 1.0 : smoothstep(0.35, 0.75, (lightness(c) - darkest) / range));
}

void main() {
    for (int i = 0; i < GRID * GRID; i++) {
        vec4 c = texture(source, (vec2(i % GRID, i / GRID) + 0.5) / float(GRID));
        if (c.a < 0.8) continue;
        darkest = min(darkest, lightness(c));
        lightest = max(lightest, lightness(c));
    }
    float reach = 0.0;   // how far from the centre the shape goes
    for (int i = 0; i < GRID * GRID; i++) {
        vec2 at = (vec2(i % GRID, i / GRID) + 0.5) / float(GRID);
        vec2 d = abs(at - 0.5) + 0.5 / float(GRID);
        if (shape(at) > 0.5) reach = max(reach, max(d.x, d.y));
    }
    float zoom = clamp(0.48 / max(reach, 0.01), 1.0, 1.5);

    float sum = 0.0;   // 4x4 samples per pixel, for smooth edges
    for (int i = 0; i < 16; i++) {
        vec2 offset = ((vec2(i % 4, i / 4) + 0.5) / 4.0 - 0.5) * pixel;
        vec2 at = (qt_TexCoord0 + offset - 0.5) / zoom + 0.5;
        if (at == clamp(at, 0.0, 1.0)) sum += shape(at);
    }
    fragColor = color * (sum / 16.0) * qt_Opacity;
}
