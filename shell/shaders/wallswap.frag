#version 440
// The desktop's wallpaper turning into the next one: a dithered curtain that runs down the screen. Every pixel
// takes the new picture when `progress` passes its threshold: how far down it is, loosened by the Bayer
// matrix over a band of `band` of the screen, so the edge is the shell's ordered dither, not a blur.
// Both pictures fill the screen cropped about their centre, as Image.PreserveAspectCrop does.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // the screen, px
    float cell;        // px per dither cell
    float band;        // 0..1: how much of the screen the dithered edge spans
    float progress;    // 0..1
    float aspect0;     // width / height of each picture
    float aspect1;
    vec4 bg;           // under a picture that did not load
    float has0;
    float has1;
};
layout(binding = 1) uniform sampler2D src0;   // the old wallpaper
layout(binding = 2) uniform sampler2D src1;   // the new one

float bayer2(vec2 a) { a = floor(a); return fract(dot(a, vec2(0.5, a.y * 0.75))); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

vec2 crop(vec2 uv, float aspect) {
    if (aspect <= 0.0) return uv;
    float r = aspect / max(size.x / max(size.y, 1.0), 0.01);
    if (r > 1.0) uv.x = 0.5 + (uv.x - 0.5) / r;
    else uv.y = 0.5 + (uv.y - 0.5) * r;
    return uv;
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 c = floor(px / cell);
    float th = qt_TexCoord0.y * (1.0 - band) + (bayer8(c) + 0.5 / 64.0) * band;
    bool fresh = th < progress;
    vec4 col = bg;
    if (fresh) { if (has1 > 0.5) col = texture(src1, crop(qt_TexCoord0, aspect1)); }
    else if (has0 > 0.5) col = texture(src0, crop(qt_TexCoord0, aspect0));
    fragColor = col * qt_Opacity;
}
