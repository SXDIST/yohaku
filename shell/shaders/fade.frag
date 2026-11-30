#version 440
// Fades the right end of a layered item to transparent: the bar's lyric line ends in air, not in a box
// painted over the grain.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float from;        // 0..1 along x where the fade starts
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float k = 1.0 - smoothstep(from, 1.0, qt_TexCoord0.x);
    fragColor = texture(source, qt_TexCoord0) * k * qt_Opacity;
}
