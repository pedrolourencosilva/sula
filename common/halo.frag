#version 440
// A soft shadow behind the white text of the floating bar: only along the parts of the wallpaper
// where the text would not be readable, and as dense as each of them needs (BarTone.shade).
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/halo.frag.qsb common/halo.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float upright;
    vec2 pixel;    // a pixel of the bar, from 0 to 1
    vec4 color;
    mat4 needs;    // of 16 parts along the bar, 0 to 1
};
layout(binding = 1) uniform sampler2D source;

const int REACH = 7;
const float STEP = 1.0;     // pixels between two samples: more, and a grid showed in it
const float SIGMA = 3.6;    // how soft

float need(int i) { i = clamp(i, 0, 15); return needs[i / 4][i % 4]; }

void main() {
    float at = (upright > 0.5 ? qt_TexCoord0.y : qt_TexCoord0.x) * 16.0 - 0.5;
    int cell = int(floor(at));
    float dense = mix(need(cell), need(cell + 1), smoothstep(0.0, 1.0, at - float(cell)));
    if (dense < 0.004) { fragColor = vec4(0.0); return; }
    float sum = 0.0, all = 0.0;
    for (int y = -REACH; y <= REACH; y++) for (int x = -REACH; x <= REACH; x++) {
        vec2 d = vec2(x, y) * STEP;
        float w = exp(-dot(d, d) / (2.0 * SIGMA * SIGMA));
        // The box under the pointer is no text: it is fainter than all of it
        sum += w * smoothstep(0.18, 0.4, texture(source, qt_TexCoord0 + d * pixel).a);
        all += w;
    }
    // Thin strokes cover little: brought up, so that it is whole right beside them and still goes away softly
    float near = 1.0 - exp(-6.0 * sum / all);
    float a = dense * near * qt_Opacity;
    fragColor = vec4(color.rgb * a, a);
}
