#version 440
// The word being sung fills from left to right: its bright copy shows up to `edge` (0..1 across the word)
// with a soft front `feather` wide, so the fill glides through the letters instead of stepping by words.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float edge;        // 0..1
    float feather;     // width of the soft front, as a fraction of the word
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float e = edge * (1.0 + feather);
    float a = 1.0 - smoothstep(e - feather, e, qt_TexCoord0.x);
    fragColor = texture(source, qt_TexCoord0) * a * qt_Opacity;
}
