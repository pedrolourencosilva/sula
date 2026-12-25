#version 440
// One blur of a picture, read whole (level 0): its smaller levels can keep an older picture. For the measured optics
// of the liquid glass (pieces/Softened.qml). Build: /usr/lib/qt6/bin/qsb --qt6 -o soften.frag.qsb soften.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 apart;   // one step, in the picture's coordinates
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int y = -3; y <= 3; y++) {
        for (int x = -3; x <= 3; x++) {
            float k = exp(-float(x * x + y * y) / 4.5);   // sigma 1.5 steps
            sum += k * textureLod(source, qt_TexCoord0 + vec2(x, y) * apart, 0.0).rgb;
            total += k;
        }
    }
    fragColor = vec4(sum / total, 1.0) * qt_Opacity;
}
