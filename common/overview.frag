#version 440
// Round the still picture directly, without allocating a second full-size mask.
// /usr/lib/qt6/bin/qsb --qt6 -o common/overview.frag.qsb common/overview.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 distanceToCorner = abs(qt_TexCoord0 - 0.5) * size - size * 0.5 + radius;
    float edge = length(max(distanceToCorner, 0.0)) - radius;
    float pixel = max(fwidth(edge), 0.001);
    fragColor = texture(source, qt_TexCoord0) * qt_Opacity * (1.0 - smoothstep(-pixel, pixel, edge));
}
