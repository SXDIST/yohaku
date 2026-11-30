#version 440
// An app icon in the shell's ink. mode 0: the icon in bone, its brightness as opacity (rows; small sizes
// cannot hold a halftone). mode 1: a halftone of square dots like the wallpaper, dot size by brightness, on
// a faint grid; dots switch on in Bayer order as `progress` runs 0 → 1 (the preview's reveal).
// The source for mode 1 is the icon at about one texel per dot, so one sample per dot is its average.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;          // rgb, a = 1
    vec2 size;         // item size in px
    float mode;        // 0 tone, 1 dots
    float cells;       // dots across the whole item (mode 1)
    float inset;       // margin around the icon, as a fraction of the item (mode 1)
    float grid;        // alpha of the faint grid dots
    float progress;    // reveal, 0..1
};
layout(binding = 1) uniform sampler2D source;

// Written for GLSL 100 es too: no array constructors, no integer %.
float bayer2(vec2 a) { a = floor(a); return fract(dot(a, vec2(0.5, a.y * 0.75))); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

// how much ink a texel carries: the icon's shape always shows a little, its light marks the most
float level(vec4 t) {
    if (t.a < 0.004) return 0.0;
    vec3 c = t.rgb / t.a;                                   // Qt's textures are premultiplied
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    return t.a * (0.12 + 0.88 * smoothstep(0.30, 0.85, l));
}

void main() {
    if (mode < 0.5) {
        float v = level(texture(source, qt_TexCoord0));
        fragColor = vec4(ink.rgb, 1.0) * v * qt_Opacity;
        return;
    }
    vec2 px = qt_TexCoord0 * size;
    float pitch = size.x / cells;
    vec2 cell = floor(px / pitch);
    vec2 local = px - (cell + 0.5) * pitch;                 // from the dot's centre
    vec2 uv = ((cell + 0.5) * pitch / size - inset) / (1.0 - 2.0 * inset);
    float v = 0.0;
    if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) v = level(texture(source, uv));
    if (bayer8(cell) >= progress) v = 0.0;                  // not revealed yet
    float d = max(abs(local.x), abs(local.y));
    float a = 0.0;
    if (v > 0.04) {
        if (d <= pitch * (0.09 + 0.33 * min(v, 1.0))) a = min(1.0, 0.45 + 0.7 * v);
    } else if (d <= max(0.5, pitch * 0.07)) a = grid;
    fragColor = vec4(ink.rgb, 1.0) * a * qt_Opacity;
}
