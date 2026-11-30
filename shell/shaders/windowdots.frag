#version 440
// Dots over a window without focus (dots/WindowDots.qml), drawn like the covers and the dot wallpaper: square
// dots of `dot` px on a grid with `gap` px between them, on the window's own grid. Each cell paints its gap
// with `gapColor` and its dot with `dotColor`: a dark gap and a lightly dimmed dot turn the window into a dot
// matrix of itself ("matrix"); a bone or dark dot and a clear gap lay a dot screen over it.
// Which cells take part is a 4×4 Bayer dither of `density`: everywhere (`even`) or a vignette (dense at the
// edges, none from 30 % inwards). `progress` dissolves the cells in and out in the same order. `hole`
// (x, y, w, h in the item, w 0 = none) stays clean: the window with focus floating above this one. Corners
// of `radius` stay clean as niri cuts them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // the item, logical px
    float dotSize;     // logical px (whole physical pixels)
    float gapSize;     // logical px
    float density;     // 0..1
    float even;        // 0 vignette · 1 everywhere
    float progress;    // 0..1, the dissolve
    float radius;      // the window's corner radius, logical px
    vec4 dotColor;     // premultiplied
    vec4 gapColor;     // premultiplied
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
    float pitch = dotSize + gapSize;
    vec2 c = floor(p / pitch);
    vec2 origin = c * pitch;
    bool inGap = p.x - origin.x >= dotSize || p.y - origin.y >= dotSize;

    if (hole.z > 0.0 && origin.x + pitch > hole.x && origin.x < hole.x + hole.z
        && origin.y + pitch > hole.y && origin.y < hole.y + hole.w) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 fromEdge = min(origin, size - origin - pitch);
    if (radius > 0.0) {
        // a cell inside the rounded corner's square that the arc leaves outside stays clean
        vec2 k = max(vec2(radius) - fromEdge - vec2(pitch * 0.5), vec2(0.0));
        if (length(k) > radius - pitch * 0.5) { fragColor = vec4(0.0); return; }
    }

    vec2 depth = fromEdge / max(size * 0.3, vec2(1.0));
    float t = clamp(min(depth.x, depth.y), 0.0, 1.0);
    float d = density * mix((1.0 - t) * (1.0 - t), 1.0, even) * progress;

    float on = (bayer4(c) + 0.5) / 16.0 < d ? 1.0 : 0.0;
    fragColor = (inGap ? gapColor : dotColor) * (on * qt_Opacity);
}
