#version 440
// The settings window going into the bar, for the Edit bar. Its side nearest the bar reaches it and narrows to a neck first,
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
    vec4 room;     // width and height of the screen, and the side: 0 top, 1 bottom, 2 left, 3 right
};
void main() {
    uv = qt_MultiTexCoord0;
    int side = int(room.z + 0.5);
    // All of it as if the bar were on top: x along it, y away from it
    vec2 part = side == 0 ? uv : side == 1 ? vec2(uv.x, 1.0 - uv.y) : side == 2 ? uv.yx : vec2(uv.y, 1.0 - uv.x);
    vec4 at = side == 0 ? home : side == 1 ? vec4(home.x, room.y - home.y - home.w, home.zw)
        : side == 2 ? home.yxwz : vec4(home.y, room.x - home.x - home.z, home.wz);
    float reach = smoothstep(0.0, 0.45, t);                 // the top goes up to the bar
    float follow = smoothstep(0.2, 1.0, t);                 // the bottom comes after
    float bend = smoothstep(0.0, 0.4, t);                   // the sides draw in
    float top = mix(at.y, bar, reach);
    float bottom = mix(at.y + at.w, bar, follow);
    float y = mix(top, bottom, part.y);
    float k = smoothstep(0.0, 1.0, clamp((y - bar) / (at.y + at.w - bar), 0.0, 1.0));
    float width = mix(at.z, mix(neck, at.z, k), bend);
    float middle = mix(at.x + at.z * 0.5, aim, bend * (1.0 - k));
    float x = middle + (part.x - 0.5) * width;
    vec2 p = side == 0 ? vec2(x, y) : side == 1 ? vec2(x, room.y - y) : side == 2 ? vec2(y, x) : vec2(room.x - y, x);
    gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
