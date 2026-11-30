#version 440
// Dots over a window without focus (dots/WindowDots.qml): square dots of `cell` logical px on the window's
// own grid, a 4×4 Bayer dither like the dot wallpapers. Either a vignette (`density` of the cells at the
// edges, none from 30 % inwards) or, with `even`, one even screen of `density`. `progress` dissolves them
// in and out in the same Bayer order. `hole` (x, y, w, h in the item, w 0 = none) stays clean: the window
// with focus floating above this one. Corners of `radius` stay clean as niri cuts them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // the item, logical px
    float cell;        // one dot, logical px (whole physical pixels)
    float density;     // 0..1
    float even;        // 0 vignette · 1 even screen
    float progress;    // 0..1, the dissolve
    float radius;      // the window's corner radius, logical px
    vec4 color;        // premultiplied
    vec4 hole;
};

// 4×4 Bayer matrix, 0..15
float bayer4(vec2 c) {
    vec2 a = mod(c, 2.0);
    vec2 b = mod(floor(c / 2.0), 2.0);
    return 4.0 * (2.0 * a.x + 3.0 * a.y - 4.0 * a.x * a.y) + (2.0 * b.x + 3.0 * b.y - 4.0 * b.x * b.y);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = floor(p / cell);
    vec2 origin = c * cell;

    if (hole.z > 0.0 && origin.x + cell > hole.x && origin.x < hole.x + hole.z
        && origin.y + cell > hole.y && origin.y < hole.y + hole.w) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 fromEdge = min(origin, size - origin - cell);
    if (radius > 0.0) {
        // a cell inside the rounded corner's square that the arc leaves outside stays clean
        vec2 k = max(vec2(radius) - fromEdge - vec2(cell * 0.5), vec2(0.0));
        if (length(k) > radius - cell * 0.5) { fragColor = vec4(0.0); return; }
    }

    vec2 depth = fromEdge / max(size * 0.3, vec2(1.0));
    float t = clamp(min(depth.x, depth.y), 0.0, 1.0);
    float d = density * mix((1.0 - t) * (1.0 - t), 1.0, even) * progress;

    float on = (bayer4(c) + 0.5) / 16.0 < d ? 1.0 : 0.0;
    fragColor = color * (on * qt_Opacity);
}
