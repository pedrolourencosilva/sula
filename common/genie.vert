#version 440
// The settings window going into the bar, for the Edit bar. Its top reaches the bar and narrows to a neck first,
// then the rest follows up the funnel.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/genie.vert.qsb common/genie.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;       // 0 in its place, 1 in the bar
    float bar;     // where the bar ends
    float neck;    // width of the way in
    float aim;     // its middle
    vec4 home;     // x, y, width, height of the window
    vec2 size;     // of the window, again, for the corners
};
void main() {
    uv = qt_MultiTexCoord0;
    float reach = smoothstep(0.0, 0.45, t);                 // the top goes up to the bar
    float follow = smoothstep(0.2, 1.0, t);                 // the bottom comes after
    float bend = smoothstep(0.0, 0.4, t);                   // the sides draw in
    float top = mix(home.y, bar, reach);
    float bottom = mix(home.y + home.w, bar, follow);
    float y = mix(top, bottom, uv.y);
    float k = smoothstep(0.0, 1.0, clamp((y - bar) / (home.y + home.w - bar), 0.0, 1.0));
    float width = mix(home.z, mix(neck, home.z, k), bend);
    float middle = mix(home.x + home.z * 0.5, aim, bend * (1.0 - k));
    gl_Position = qt_Matrix * vec4(middle + (uv.x - 0.5) * width, y, 0.0, 1.0);
}
