#version 440
// Dot-matrix spectrum: one quad for the whole matrix. 64 band values (and their falling peaks) arrive as
// 16 + 16 vec4 uniforms; each column samples them linearly, so any column count works (5 in the bar,
// 170 in the player, one per 3 px along the bar's edge).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;          // rgb, a = 1
    vec2 size;         // item size in px
    float cols;
    float rows;
    float dotSize;     // px
    float gap;         // px
    float off;         // alpha of unlit dots
    float peaks;       // 1 = draw peak dots
    vec4 b0; vec4 b1; vec4 b2; vec4 b3; vec4 b4; vec4 b5; vec4 b6; vec4 b7;
    vec4 b8; vec4 b9; vec4 b10; vec4 b11; vec4 b12; vec4 b13; vec4 b14; vec4 b15;
    vec4 p0; vec4 p1; vec4 p2; vec4 p3; vec4 p4; vec4 p5; vec4 p6; vec4 p7;
    vec4 p8; vec4 p9; vec4 p10; vec4 p11; vec4 p12; vec4 p13; vec4 p14; vec4 p15;
};

// Written for GLSL 100 es too (what the GL backend runs here): no array constructors, no integer %.
vec4 pick(vec4 a0, vec4 a1, vec4 a2, vec4 a3, vec4 a4, vec4 a5, vec4 a6, vec4 a7,
          vec4 a8, vec4 a9, vec4 a10, vec4 a11, vec4 a12, vec4 a13, vec4 a14, vec4 a15, float q) {
    if (q < 8.0) {
        if (q < 4.0) return q < 2.0 ? (q < 1.0 ? a0 : a1) : (q < 3.0 ? a2 : a3);
        return q < 6.0 ? (q < 5.0 ? a4 : a5) : (q < 7.0 ? a6 : a7);
    }
    if (q < 12.0) return q < 10.0 ? (q < 9.0 ? a8 : a9) : (q < 11.0 ? a10 : a11);
    return q < 14.0 ? (q < 13.0 ? a12 : a13) : (q < 15.0 ? a14 : a15);
}
float comp(vec4 v, float k) { return k < 2.0 ? (k < 1.0 ? v.x : v.y) : (k < 3.0 ? v.z : v.w); }
float band(float i) {
    float q = floor(i / 4.0);
    return comp(pick(b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, b12, b13, b14, b15, q), i - q * 4.0);
}
float peak(float i) {
    float q = floor(i / 4.0);
    return comp(pick(p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13, p14, p15, q), i - q * 4.0);
}
float sampleBands(float t, bool pk) {          // t in 0..1 across the 64 bands
    float x = clamp(t, 0.0, 1.0) * 63.0;
    float i = floor(x);
    float j = min(i + 1.0, 63.0);
    float f = x - i;
    return pk ? mix(peak(i), peak(j), f) : mix(band(i), band(j), f);
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    float pitch = dotSize + gap;
    float col = floor(px.x / pitch);
    // inside a dot? (the matrix is anchored to the bottom-left)
    float yb = size.y - px.y;                     // distance from the bottom
    float row = floor(yb / pitch);
    if (col >= cols || row >= rows || mod(px.x, pitch) >= dotSize || mod(yb, pitch) >= dotSize) {
        fragColor = vec4(0.0);
        return;
    }
    float t = cols > 1.0 ? col / (cols - 1.0) : 0.0;
    float lit = max(1.0, floor(sampleBands(t, false) * rows + 0.5));
    float a = off;
    if (row < lit) {
        float k = (row + 1.0) / lit;
        a = 0.16 + 0.74 * k * k;                   // each column brightest at its top
    } else if (peaks > 0.5) {
        float pr = floor(sampleBands(t, true) * rows + 0.5);
        if (row == pr && pr >= lit) a = 0.8;
    }
    fragColor = vec4(ink.rgb, 1.0) * a * qt_Opacity;
}
