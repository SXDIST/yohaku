#version 440
// The live eye wallpaper (wallpaper/Eye): a drawn picture (assets/eye/, made by dev/eye/) that moves.
// Two layers: `base` is the whole picture, transparent where the eyeball shows (the lashes and hair inside the
// opening stay in it, in front); `eyeball` is the picture over the opening's box with those lashes taken out.
// Looking (`look`) moves the eyeball, not a cut-out iris: each point of it is drawn from where it was, displaced
// most at the iris and not at all at the lids and the corners, so the iris slides and the white gives way, with
// nothing but the picture's own pixels. `pupil` widens the slit the same way, by spreading the iris' middle.
// A blink (`open` → 0) pulls the upper lid down to the lower one: everything above the moving lid line is the
// picture shifted down by how far the line has gone, so the lashes come down with the skin.
// The picture fills the item as Image.PreserveAspectCrop does. The numbers below are dev/eye/layers.py's
// (geometry.json): the picture's size, the lids as polynomials over the opening's span, the iris' ellipse.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // the item, px
    vec2 look;         // yaw, pitch in radians
    float open;        // 1 open, 0 shut
    float pupil;       // 0 narrow .. 1 wide
};
layout(binding = 1) uniform sampler2D base;
layout(binding = 2) uniform sampler2D eyeball;

const vec2 IMG = vec2(2560.0, 1440.0);
const vec4 BOX = vec4(830.0, 540.0, 1680.0, 900.0);       // the eyeball's box: x0 y0 x1 y1
const vec2 SPAN = vec2(850.0, 1652.0);                     // the opening, inner to outer corner
const vec2 IC = vec2(1218.0, 702.0);                       // the iris: centre, semi-axes, tilt
const vec2 IAX = vec2(250.0, 262.0);
const float IROT = -0.13962634;

// the lids' edges in picture px (y down), over s = 0..1 across the span (numpy polyfit, highest power first)
float upperLid(float s) {
    return ((((((-642.98976 * s + 3191.61083) * s - 7046.09745) * s + 7061.36511) * s - 2381.58945) * s
            - 356.80704) * s + 817.38689);
}
float lowerLid(float s) {
    return (((((-436.62420 * s + 566.17034) * s - 217.95443) * s - 358.84273) * s + 272.35664) * s + 818.48234);
}
float spanOf(float x) { return clamp((x - SPAN.x) / (SPAN.y - SPAN.x), 0.0, 1.0); }

void main() {
    // the picture's px under this one, cropped about the centre
    float k = max(size.x / IMG.x, size.y / IMG.y);
    vec2 ip = (qt_TexCoord0 * size - 0.5 * size) / k + 0.5 * IMG;

    float s = spanOf(ip.x);
    float inSpan = step(SPAN.x, ip.x) * step(ip.x, SPAN.y);
    float U = upperLid(s), L = lowerLid(s);
    float shut = clamp(1.0 - open, 0.0, 1.0);
    float C = mix(U, L, shut);                               // where the upper lid's edge is now

    // above the moving lid: the picture slid down; the slide fades out well above the eye
    if (inSpan > 0.5 && shut > 0.0 && ip.y < C) {
        float w = smoothstep(U - 300.0, U - 40.0, ip.y);
        fragColor = vec4(texture(base, vec2(ip.x, ip.y - (C - U) * w) / IMG).rgb, 1.0) * qt_Opacity;
        return;
    }

    vec4 b = texture(base, ip / IMG);
    vec3 col = b.rgb;
    if (b.a < 0.999) {
        // how much this point of the eyeball moves: all of it round the iris, nothing at the lids or corners
        float depth = clamp((ip.y - U) / max(L - U, 1.0), 0.0, 1.0);
        float wy = smoothstep(0.0, 0.35, depth) * smoothstep(1.0, 0.65, depth);
        float wx = smoothstep(0.0, 0.42, s) * smoothstep(1.0, 0.6, s);
        float w = wx * mix(0.7, 1.0, wy);
        vec2 off = vec2(look.x * 210.0, -look.y * 70.0);
        vec2 src = ip - off * w;
        // the slit widens: inside the iris, points are drawn from nearer its middle line
        vec2 d = src - (IC + off * w);
        float cr = cos(IROT), sr = sin(IROT);
        float u = (d.x * cr + d.y * sr) / IAX.x;
        float r = length(vec2(u, (-d.x * sr + d.y * cr) / IAX.y));
        float pull = 0.045 * clamp(pupil, 0.0, 1.0) * (1.0 - smoothstep(0.55, 0.9, r)) * (1.0 - smoothstep(0.0, 0.5, abs(u)));
        src -= vec2(cr, sr) * sign(u) * min(abs(u), pull) * IAX.x;
        vec3 eye = texture(eyeball, (src - BOX.xy) / (BOX.zw - BOX.xy)).rgb;
        col = mix(eye, b.rgb, b.a);
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
