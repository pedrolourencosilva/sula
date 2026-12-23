#version 440
// How strong the shadow of a menu is (shadow.frag), by the whole of what is behind it, as the dock's (liquid.frag):
// deeper over text, faint over a plain light. Worked out once for each corner.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o common/shadow.vert.qsb common/shadow.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out float level;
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
};
layout(binding = 1) uniform sampler2D source;

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
    level = 1.0;
    if (follows <= 0.0) return;
    float light = 0.0, busy = 0.0;   // busy: 0 plain, 1 text or another fine pattern
    for (int i = 0; i < 64; i++) {
        vec2 at = size * (vec2(i % 8, i / 8) + 0.5) / 8.0;
        at = clamp(view.xy + view.zw * (turned > 0.0 ? at.yx : at), 0.0, 1.0);
        vec3 wide = textureLod(source, at, 4.0).rgb;
        light += dot(wide, vec3(0.299, 0.587, 0.114)) / 64.0;
        busy += dot(abs(textureLod(source, at, 0.5).rgb - wide), vec3(0.333)) / 64.0;
    }
    busy = clamp(busy * 9.0, 0.0, 1.0);
    level = mix(1.0, (0.75 + 0.6 * busy) * (1.0 - 0.6 * smoothstep(0.55, 0.95, light) * (1.0 - busy)), follows);
}
