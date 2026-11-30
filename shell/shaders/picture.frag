#version 440
// A picture as the player's dot matrix (covers, the wallpaper chooser): square dots of one size on a grid, each
// as bright as the picture is there (the spectrum's shading), dark parts left as the faint unlit grid. A new
// picture replaces the old one dot by dot in Bayer order as `progress` runs 0 → 1. The picture fills the item
// (`frame` = its width / height, 1 for a cover), cropped about its centre.
// The sources are the covers decoded at one texel per dot of the largest size (`texels`): there a dot reads its
// texel exactly; smaller sizes average four taps. A light unsharp mask against the four neighbouring dots and
// an S-curve keep edges and faces legible at a hundred dots across.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;          // rgb, a = 1
    vec2 size;         // item size in px
    float dotSize;     // px
    float gap;         // px
    float off;         // alpha of unlit dots
    float progress;    // old → new, 0..1
    float hasOld;      // 1 when src0 holds the previous cover
    float hasNew;      // 1 when src1 holds a cover
    float aspect0;     // width / height of each source (centre-cropped to a square)
    float aspect1;
    float texels;      // the sources' size
    float frame;       // the item's width / height: what the sources are cropped to
};
layout(binding = 1) uniform sampler2D src0;
layout(binding = 2) uniform sampler2D src1;

// Written for GLSL 100 es too: no array constructors, no integer %.
float bayer2(vec2 a) { a = floor(a); return fract(dot(a, vec2(0.5, a.y * 0.75))); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

vec2 crop(vec2 uv, float aspect) {          // the centre of a source shaped otherwise than the item
    if (aspect <= 0.0) return uv;
    float r = aspect / max(frame, 0.01);
    if (r > 1.0) uv.x = 0.5 + (uv.x - 0.5) / r;
    else uv.y = 0.5 + (uv.y - 0.5) * r;
    return uv;
}
float lum(vec4 t) { return dot(t.rgb, vec3(0.2126, 0.7152, 0.0722)); }
float tap0(vec2 uv, float aspect) { return lum(texture(src0, crop(uv, aspect))); }
float tap1(vec2 uv, float aspect) { return lum(texture(src1, crop(uv, aspect))); }
// a dot's brightness, sharpened against its neighbours, → its alpha; black stays the unlit grid
float tone(float l, float around) {
    l = clamp(l + 0.8 * (l - around), 0.0, 1.0);
    float v = smoothstep(0.02, 0.88, l);
    return v < 0.04 ? off : 0.08 + 0.90 * v;
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    float pitch = dotSize + gap;
    vec2 cell = floor(px / pitch);
    if (px.x - cell.x * pitch >= dotSize || px.y - cell.y * pitch >= dotSize) { fragColor = vec4(0.0); return; }
    vec2 n = floor((size + gap) / pitch);   // dots across and down
    if (cell.x >= n.x || cell.y >= n.y) { fragColor = vec4(0.0); return; }
    vec2 uv = (cell + 0.5) / n;
    vec2 d = 1.0 / n;                       // one dot in uv
    vec2 q = texels > 1.5 * n.x ? 0.25 * d : vec2(0.0);   // fewer dots than texels: average four taps
    bool fresh = bayer8(cell) < progress;
    float a = off;
    if (fresh) {
        if (hasNew > 0.5) {
            float l = 0.25 * (tap1(uv + vec2(-q.x, -q.y), aspect1) + tap1(uv + vec2(q.x, -q.y), aspect1)
                            + tap1(uv + vec2(-q.x, q.y), aspect1) + tap1(uv + vec2(q.x, q.y), aspect1));
            float r = 0.25 * (tap1(uv + vec2(d.x, 0.0), aspect1) + tap1(uv - vec2(d.x, 0.0), aspect1)
                            + tap1(uv + vec2(0.0, d.y), aspect1) + tap1(uv - vec2(0.0, d.y), aspect1));
            a = tone(l, r);
        }
    } else if (hasOld > 0.5) {
        float l = 0.25 * (tap0(uv + vec2(-q.x, -q.y), aspect0) + tap0(uv + vec2(q.x, -q.y), aspect0)
                        + tap0(uv + vec2(-q.x, q.y), aspect0) + tap0(uv + vec2(q.x, q.y), aspect0));
        float r = 0.25 * (tap0(uv + vec2(d.x, 0.0), aspect0) + tap0(uv - vec2(d.x, 0.0), aspect0)
                        + tap0(uv + vec2(0.0, d.y), aspect0) + tap0(uv - vec2(0.0, d.y), aspect0));
        a = tone(l, r);
    }
    fragColor = vec4(ink.rgb, 1.0) * a * qt_Opacity;
}
