#version 440
// A picture shown as it is, arriving in Bayer dots (the clipboard's preview): a cell of `cell` px shows once
// `progress` passes its place in the 8×8 ordered matrix, the way covers turn, but the picture is not redrawn.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // px
    float cell;        // px per dot
    float progress;    // 0..1
};
layout(binding = 1) uniform sampler2D source;

float bayer2(vec2 a) { a = floor(a); return fract(dot(a, vec2(0.5, a.y * 0.75))); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

void main() {
    vec2 c = floor(qt_TexCoord0 * size / cell);
    float on = bayer8(c) + 0.5 / 64.0 < progress ? 1.0 : 0.0;
    fragColor = texture(source, qt_TexCoord0) * on * qt_Opacity;
}
