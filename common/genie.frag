#version 440
// What is drawn on the genie's mesh: the picture of the window, its corners rounded.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/genie.frag.qsb common/genie.frag
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float bar;
    float neck;
    float aim;
    vec4 home;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 p = uv * size - size * 0.5;
    vec2 q = abs(p) - size * 0.5 + 17.0;
    float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - 17.0;
    float soft = max(fwidth(d), 0.001);
    float cover = clamp(0.5 - d / soft, 0.0, 1.0);
    vec4 c = texture(source, uv);
    fragColor = c * cover * (1.0 - smoothstep(0.85, 1.0, t)) * qt_Opacity;
}
