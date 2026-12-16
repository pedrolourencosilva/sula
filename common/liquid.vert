#version 440
// What the liquid glass knows of the whole of what is behind it, worked out once for each corner of the plate.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/liquid.vert.qsb common/liquid.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out vec3 ambient;   // its colour
layout(location = 2) out float busy;     // 0 plain, 1 text or another fine pattern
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

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
    ambient = vec3(0.0);
    busy = 0.0;
    for (int i = 0; i < 48; i++) {
        vec2 at = (place.xy + place.zw * (vec2(i % 16, i / 16) + 0.5) / vec2(16.0, 3.0)) / room;
        vec3 wide = textureLod(source, at, 5.0).rgb;
        ambient += wide / 48.0;
        busy += dot(abs(textureLod(source, at, 1.5).rgb - wide), vec3(0.333)) / 48.0;
    }
    busy = clamp(busy * 9.0, 0.0, 1.0);
}
