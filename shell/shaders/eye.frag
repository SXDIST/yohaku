#version 440
// The live eye wallpaper (wallpaper/Eye): a drawn, anime-like eye in bone line art on black, worked out per
// dot in one quad. Everything is procedural. The eyeball is a sphere seen from the front: the iris is the part
// of it round where it looks (`look`), a tall oval with a dark top and a light lower crescent, a ring at its edge
// and the drawn highlights on it, so it slides and squashes as it turns. The lids are two curves that meet in a
// downward arc when `open` falls to 0; the lash line rides the upper one, with a wing and single lashes at the
// outer corner; a crease, a lower line and a thin brow complete it.
// Each dot's tone goes through the ordered dither in many levels on a fine grid, so the dots read as a
// texture, not as pixels; the iris takes the signal colour, lighter below, everything else is bone.
// Eye units: (0,0) the eye's middle, y up; the screen's height is `span` of them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // the item in device px
    float cell;        // device px from one dot to the next
    float dotSize;     // device px: the dot itself (the rest is the gap)
    vec2 centre;       // the eye's middle, 0..1 of the item
    float span;        // the screen's height in eye units (bigger = smaller eye)
    vec2 look;         // yaw, pitch in radians: where it looks (+x right, +y up)
    float open;        // 1 open, 0 shut
    float pupil;       // 0 narrow .. 1 wide
    float ink;         // 0..1, how bright the ink is
    vec4 bone;
    vec4 red;
};

// Written for GLSL 100 es too: no array constructors, no integer %.
float bayer2(vec2 a) { a = floor(a); return fract(dot(a, vec2(0.5, a.y * 0.75))); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

const float HALF = 1.0;      // half the opening's width; the nose is to the left, the wing to the right
float upperLid(float t) { float s = max(1.0 - t * t, 0.0); return 0.5 * pow(s, 0.5) * (1.0 + 0.1 * t) + 0.03 * t; }
float lowerLid(float t) { float s = max(1.0 - t * t, 0.0); return -0.34 * pow(s, 0.85) * (1.0 - 0.12 * t) + 0.03 * t; }
float shutLid(float t) { return 0.85 * lowerLid(t) - 0.01; }  // where the lids meet when shut: a downward arc, low

// a soft line: 1 on it, 0 a `soft` beyond its half width `w`
float line(float d, float w, float soft) { return 1.0 - smoothstep(w, w + soft, abs(d)); }

// a tapering, bending stroke from `b` along angle `a` (radians from straight up, + leans right)
float stroke(vec2 p, vec2 b, float a, float len, float w, float bend, float soft) {
    vec2 dir = vec2(sin(a), cos(a)), nrm = vec2(dir.y, -dir.x);
    vec2 q = p - b;
    float l = dot(q, dir);
    if (l < -w || l > len) return 0.0;
    float k = clamp(l / len, 0.0, 1.0);
    float off = dot(q, nrm) - bend * len * k * k;   // curls to the right of its direction
    float wid = w * (1.0 - k * 0.9);
    return 1.0 - smoothstep(wid, wid + soft, abs(off));
}

void main() {
    vec2 dpx = qt_TexCoord0 * size;
    vec2 c = floor(dpx / cell);
    vec2 inCell = dpx - c * cell;
    if (inCell.x >= dotSize || inCell.y >= dotSize) { fragColor = vec4(0.0, 0.0, 0.0, qt_Opacity); return; }
    vec2 q = (c + 0.5) * cell;
    vec2 p = (q - centre * size) / size.y * span;
    p.y = -p.y;
    float px = span / size.y * cell;                    // one dot, in eye units: the lines' softness

    float t = p.x / HALF;
    float tc = clamp(t, -1.0, 1.0);
    float o = clamp(open, 0.0, 1.0);
    float lift = look.y * 0.25;                         // the upper lid follows the gaze up and down
    float gl = lift * max(1.0 - t * t, 0.0);
    float up = mix(shutLid(tc), upperLid(tc) + gl, o);
    float lo = mix(shutLid(tc) - 0.004, lowerLid(tc) + 0.3 * gl, smoothstep(0.0, 0.2, o));
    float slope = (upperLid(clamp(tc + 0.01, -1.0, 1.0)) - upperLid(clamp(tc - 0.01, -1.0, 1.0))) / 0.02 * o;
    float above = (p.y - up) / sqrt(1.0 + slope * slope);   // distance off the upper lid, outward
    bool inside = abs(t) < 1.0 && p.y < up && p.y > lo;

    float lum = 0.0, rd = 0.0;
    if (inside) {
        // the eyeball
        vec2 b = p - vec2(0.0, 0.02);
        vec3 n = normalize(vec3(b, sqrt(max(1.0 - dot(b, b), 0.03))));
        vec3 g = vec3(sin(look.x) * cos(look.y), sin(look.y), cos(look.x) * cos(look.y));
        vec3 ex = normalize(cross(vec3(0.0, 1.0, 0.0), g));
        vec3 ey = cross(g, ex);
        vec2 uv = vec2(dot(n, ex), dot(n, ey));         // on the ball, round where it looks
        bool front = dot(n, g) > 0.0;

        // the white: a shadow under the upper lid, dimmer in the corners
        float lidShade = smoothstep(0.0, 0.24, up - p.y);
        float corner = smoothstep(0.6, 1.0, abs(t));
        float lidShade2 = smoothstep(0.0, 0.1, up - p.y);
        lum = 0.82 * mix(0.45, 1.0, lidShade) * mix(0.4, 1.0, lidShade2) * mix(1.0, 0.6, corner);
        // the tear duct at the inner corner: a little rose
        float duct = 1.0 - smoothstep(0.0, 0.07, length(vec2((t + 0.93) * 1.0, p.y - 0.5 * (up + lo))));
        lum = mix(lum, 0.5, duct);
        rd = duct * 0.8;

        // the iris: a tall oval
        vec2 iv = uv / vec2(0.41, 0.5);
        float r = length(iv);
        if (front && r < 1.03) {
            float phi = atan(iv.y, iv.x);
            // dark from the top, a light crescent below
            float down = clamp(-iv.y, -1.0, 1.0);
            float base = mix(0.14, 0.92, smoothstep(-0.45, 0.85, down));
            // fine streaks out from the pupil and a soft ring round it
            float s1 = noise(vec2(phi * 18.0, r * 2.0));
            float s2 = noise(vec2(phi * 41.0 + 3.0, r * 5.0));
            float streak = 0.78 + (0.3 + 0.25 * smoothstep(0.0, 0.8, down)) * smoothstep(0.35, 0.9, s1) * (0.6 + 0.4 * s2);
            float ring = 0.16 * exp(-pow((r - 0.55) * 9.0, 2.0));
            float iris = base * streak + ring;
            // a lighter band low in the iris
            iris += 0.2 * smoothstep(0.55, 0.9, down) * smoothstep(0.95, 0.6, r);
            // a fine ring of pattern, a darker one round the pupil, the dark edge
            iris *= 1.0 - 0.25 * line(r - 0.76, 0.012, 0.02);
            iris *= mix(1.0, 0.1, smoothstep(0.8, 0.96, r));
            // a thin crescent of reflected light along the lower right of the edge
            float arc = line(r - 0.86, 0.018, 0.02) * smoothstep(0.1, 0.6, down) * smoothstep(-0.4, 0.3, iv.x);
            iris = mix(iris, 0.95, 0.7 * arc);
            iris *= mix(0.35, 1.0, lidShade);
            // the pupil: a smaller tall oval
            float pr = mix(0.32, 0.48, clamp(pupil, 0.0, 1.0));
            float pd = length(iv / vec2(pr * 0.8, pr));
            iris *= 1.0 - 0.35 * line(pd - 1.15, 0.06, 0.08);
            iris *= mix(0.05, 1.0, smoothstep(0.9, 1.08, pd));
            float edge = smoothstep(0.98, 1.03, r);
            lum = mix(iris, lum, edge);
            rd = mix(mix(1.0, 0.6, smoothstep(0.2, 0.9, down)), rd, edge);

            // drawn highlights, fixed to the iris: a big soft one up left, a small one down right, sparkles
            float h1 = 1.0 - smoothstep(0.8, 1.0, length((iv - vec2(-0.34, 0.34)) / vec2(0.24, 0.3)));
            float h2 = 1.0 - smoothstep(0.7, 1.0, length((iv - vec2(0.36, -0.42)) / vec2(0.11, 0.1)));
            float h3 = 1.0 - smoothstep(0.5, 1.0, length(iv - vec2(-0.1, -0.62)) / 0.05);
            float h4 = 1.0 - smoothstep(0.5, 1.0, length(iv - vec2(0.5, 0.24)) / 0.04);
            float hl = max(max(h1, h2 * 0.95), max(h3 * 0.8, h4 * 0.7)) * (1.0 - edge);
            lum = mix(lum, 1.0, hl);
            rd *= 1.0 - hl;
        }
        // the lower rim: a soft light along the lower lid
        lum += 0.1 * line(p.y - lo, 0.004, 0.02) * (1.0 - corner);
    } else {
        // all around: line art on black
        // the lash line: thin at the nose, heavy towards the outer corner
        float wl = mix(0.012, 0.05, smoothstep(-0.8, 0.75, t)) * step(-0.97, t);
        float l = (1.0 - smoothstep(wl, wl + px * 1.2, above)) * step(-0.006, above) * step(abs(t), 1.0);
        // the wing: out of the outer corner, up and away; down with the lid when it shuts
        float s = (p.x - 0.9) / 0.3;
        if (s > 0.0 && s < 1.0) {
            float y0 = mix(shutLid(0.9), upperLid(0.9) + lift * 0.19, o);
            float wy = y0 + 0.02 + 0.13 * s * s + 0.04 * s;
            float ww = 0.045 * (1.0 - s) + 0.003;
            l = max(l, 1.0 - smoothstep(ww, ww + px * 1.2, abs(p.y - wy)));
        }
        // single lashes on the outer part, each curling outward
        for (int i = 0; i < 5; i++) {
            float fi = float(i), f = fi / 4.0;
            float tt = 0.34 + 0.6 * pow(f, 0.8);
            float yb = mix(shutLid(tt), upperLid(tt) + lift * (1.0 - tt * tt), o) + 0.03;
            float ang = mix(0.45, 1.3, f) + 0.5 * (1.0 - o);
            float len = mix(0.08, 0.24, f * f) * mix(0.55, 1.0, o) * (0.85 + 0.3 * hash(vec2(fi, 3.0)));
            l = max(l, stroke(p, vec2(tt * HALF, yb), ang, len, mix(0.012, 0.02, f), 0.35, px * 1.2));
        }
        // and a few small ones under the outer half
        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            float tt = 0.5 + fi * 0.17;
            l = max(l, 0.55 * stroke(p, vec2(tt * HALF, lowerLid(tt) - 0.006), 3.14159 - mix(0.5, 0.9, fi / 2.0),
                                     mix(0.05, 0.075, fi / 2.0), 0.007, -0.25, px * 1.2));
        }
        // the lower line: faint, fading towards the nose
        if (abs(t) < 1.0 && p.y < 0.0)
            l = max(l, 0.45 * line(p.y - lo + 0.008, 0.004, px * 1.5) * smoothstep(-0.6, 0.3, t));
        // the crease of the lid above
        float cr = upperLid(clamp(t * 0.95, -1.0, 1.0)) + 0.1 + 0.03 * t + gl;
        l = max(l, 0.4 * line(p.y - cr, 0.0045, px * 1.5) * smoothstep(-0.75, -0.4, t) * (1.0 - smoothstep(0.75, 0.95, t)));
        // the brow: a thin arc, heavier at the nose, a hair texture along it
        float bx = (p.x - 0.08) / 1.05;
        if (abs(bx) < 1.0) {
            float by = 0.8 + 0.2 * (1.0 - bx * bx) - 0.05 * bx + lift * 0.3;
            float bw = mix(0.026, 0.004, smoothstep(-1.0, 1.0, bx));
            float hair = 0.75 + 0.25 * noise(vec2(p.x * 60.0, p.y * 9.0));
            l = max(l, 0.5 * hair * line(p.y - by, bw, px * 1.5) * smoothstep(-1.0, -0.8, bx) * (1.0 - smoothstep(0.85, 1.0, bx)));
        }
        lum = l * 0.95;
    }

    // the dot: twelve levels through the ordered dither, fine enough to read as tone
    float v = clamp(lum * ink / 0.48, 0.0, 1.0);
    float level = floor(v * 12.0 + bayer4(c)) / 12.0;
    vec3 col = mix(bone.rgb, red.rgb, clamp(rd, 0.0, 1.0));
    fragColor = vec4(col * level, 1.0) * qt_Opacity;
}
