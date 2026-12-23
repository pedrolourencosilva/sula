#version 440
// One wallpaper going into another, in a single pass: one over the other read and wrote the whole screen twice, 4K each time.
// Both are cropped to fill the screen: `a` and `b` are how much of each shows.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/fade.frag.qsb common/fade.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;   // from 0, all `under`, to 1, all `over`
    vec2 a;
    vec2 b;
};
layout(binding = 1) uniform sampler2D under;
layout(binding = 2) uniform sampler2D over;

void main() {
    vec2 p = qt_TexCoord0 - 0.5;
    fragColor = vec4(mix(texture(under, p * a + 0.5).rgb, texture(over, p * b + 0.5).rgb, t), 1.0);
}
