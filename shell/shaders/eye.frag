#version 440
// The live eye wallpaper (wallpaper/Eye): an eye drawn as the wallpaper's dots, worked out per dot in one quad.
// Everything is procedural: the eyeball is a sphere seen from the front, so the iris and pupil are the parts of
// it within an angle of where it looks (`look`), and squash into ellipses on their own as it turns; the lids
// are two curves that meet when `open` falls to 0; the skin round them is folds and wrinkles from noise.
// Each dot's tone goes through the shell's ordered dither in a few ink levels, as scripts/yohaku-wall draws a
// picture's dots; the iris and the veins take the signal colour, everything else is bone.
// The eye is `span` of the screen's height tall in its units: (0,0) its middle, y up.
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
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int k = 0; k < 4; k++) { v += a * noise(p); p = p * 2.03 + vec2(17.1, 9.7); a *= 0.5; }
    return v;
}

// the lids: heights over x (t = -1 .. 1 across the opening)
const float HALF = 1.05;     // half the opening's width
float upperLid(float t) {
    float s = clamp(1.0 - t * t, 0.0, 1.0);
    // higher towards the nose (left), as a right eye seen from the front
    return 0.56 * pow(s, 0.75) * (1.0 - 0.12 * t) - 0.04;
}
float lowerLid(float t) {
    float s = clamp(1.0 - t * t, 0.0, 1.0);
    return -0.36 * pow(s, 0.9) * (1.0 + 0.08 * t) - 0.04;
}

void main() {
    vec2 dpx = qt_TexCoord0 * size;
    vec2 c = floor(dpx / cell);
    vec2 inCell = dpx - c * cell;
    if (inCell.x >= dotSize || inCell.y >= dotSize) { fragColor = vec4(0.0, 0.0, 0.0, qt_Opacity); return; }
    vec2 q = (c + 0.5) * cell;                          // the dot's middle
    vec2 p = (q - centre * size) / size.y * span;       // eye units
    p.y = -p.y;

    float t = p.x / HALF;
    float gl = look.y * 0.18;                           // the upper lid follows the gaze up and down
    float shut = -0.06 - 0.03 * (1.0 - t * t);          // where the lids meet when shut
    float up0 = upperLid(t) + gl * clamp(1.0 - t * t, 0.0, 1.0);
    float lo0 = lowerLid(t) + 0.5 * gl * clamp(1.0 - t * t, 0.0, 1.0);
    float o = clamp(open, 0.0, 1.0);
    float up = mix(shut, up0, o);
    float lo = mix(shut, lo0, mix(0.6, 1.0, o));
    bool inside = abs(t) < 1.0 && p.y < up && p.y > lo;

    float lum = 0.0, rd = 0.0;
    if (inside) {
        // the eyeball: a sphere of radius R behind the opening
        const float R = 1.0;
        vec2 b = p - vec2(0.0, -0.02);
        float zz = R * R - dot(b, b);
        vec3 n = normalize(vec3(b, sqrt(max(zz, 0.02))));
        vec3 g = vec3(sin(look.x) * cos(look.y), sin(look.y), cos(look.x) * cos(look.y));
        float ang = acos(clamp(dot(n, g), -1.0, 1.0));
        // a frame round the gaze for the iris' angle
        vec3 ex = normalize(cross(vec3(0.0, 1.0, 0.0), g));
        vec3 ey = cross(g, ex);
        float phi = atan(dot(n, ey), dot(n, ex)) / 6.28318 + 0.5;   // 0..1

        const float IRIS = 0.44;
        float pr = mix(0.34, 0.56, clamp(pupil, 0.0, 1.0));        // pupil, of the iris
        float r = ang / IRIS;

        // the white: lit from above left, darker towards the corners and under the lids
        float sh = 0.86 + 0.14 * dot(n, normalize(vec3(-0.4, 0.5, 0.75)));
        float corner = smoothstep(0.55, 1.0, abs(t));
        float lidUp = smoothstep(0.0, 0.2, up - p.y);
        float lidLo = smoothstep(0.0, 0.09, p.y - lo);
        float white = 0.9 * sh * mix(1.0, 0.35, corner) * mix(0.25, 1.0, lidUp) * mix(0.5, 1.0, lidLo);
        // veins, towards the corners
        vec2 vp = vec2(p.x * 4.0, p.y * 9.0 + 1.4 * fbm(p * 3.0));
        float vein = 1.0 - abs(2.0 * fbm(vp * 1.8) - 1.0);
        vein = smoothstep(0.93, 0.985, vein) * smoothstep(0.35, 0.9, abs(t));
        lum = white * (1.0 - 0.35 * vein);
        rd = max(vein, 0.45 * corner);

        if (r < 1.12) {
            // fibres: streaks out from the pupil, seamless round the circle
            float N = 70.0;
            float y = r * 3.0;
            float f1 = mix(fbm(vec2(phi * N, y)), fbm(vec2((phi - 1.0) * N, y)), phi);
            float f2 = mix(noise(vec2(phi * 26.0, r * 9.0)), noise(vec2((phi - 1.0) * 26.0, r * 9.0)), phi);
            float rr = (r - pr) / (1.0 - pr);                       // 0 at the pupil, 1 at the rim
            float iris = 0.22 + 0.9 * smoothstep(0.35, 0.8, f1) * (0.55 + 0.45 * f2);
            iris *= 1.0 + 0.55 * exp(-pow((rr - 0.28) * 6.0, 2.0));   // the bright ring round the pupil
            iris *= mix(1.0, 0.15, smoothstep(0.78, 0.98, rr));        // the dark rim
            iris *= 0.7 + 0.3 * sh;
            iris *= mix(0.35, 1.0, lidUp);
            float edge = smoothstep(1.0, 1.08, r);
            lum = mix(iris, lum, edge);
            // red, with the brightest fibres going pale
            rd = mix(1.0 - 0.6 * smoothstep(0.62, 0.9, f1 * (0.6 + 0.5 * f2)), rd, edge);
            if (r < pr) {
                lum = 0.02;
                rd = 0.0;
            } else if (r < pr + 0.05) {
                lum *= smoothstep(pr, pr + 0.05, r);
            }
        }
        // light on the cornea: two points, fixed against the room, not the iris
        vec3 h = normalize(vec3(-0.35, 0.42, 1.0));
        float spec = pow(max(dot(n, h), 0.0), 900.0);
        float spec2 = pow(max(dot(n, normalize(vec3(0.16, -0.08, 1.0))), 0.0), 2600.0);
        lum = max(lum, min(1.0, 1.4 * spec + 0.9 * spec2));
        if (spec + spec2 > 0.3) rd = 0.0;
        // the wet line on the lower lid
        lum = max(lum, 0.55 * (1.0 - smoothstep(0.0, 0.025, p.y - lo)) * (1.0 - corner));
    } else {
        // the skin: folds that follow the eye's outline, broken by noise; darker away from the eye
        float tc = clamp(t, -1.0, 1.0);
        float above = p.y - up, below = lo - p.y;          // how far past each lid (inside its span)
        bool top = p.y > 0.5 * (up + lo);
        // a smooth "how far out" over the whole face: ellipses through the lids, no seam at the corners
        float s = length(vec2(p.x / HALF, (p.y + 0.04) / (top ? 0.6 + gl : 0.4))) - 1.0;
        float warp = 0.10 * fbm(p * 1.3 + 3.0) + 0.04 * fbm(p * 5.0);
        float folds = 0.5 + 0.5 * sin((s + warp) * (top ? 16.0 : 24.0));
        // wrinkles run along the folds: noise stretched round the eye, fine across it
        float ang = atan(p.y * 1.8, p.x);
        float tex = fbm(vec2(ang * 5.0, (s + warp) * 34.0) + vec2(5.0, 1.0));
        float pores = fbm(p * 26.0);
        float skin = 0.07 + 0.30 * pow(folds, 3.0) * smoothstep(0.35, 0.75, tex) + 0.14 * smoothstep(0.55, 0.8, tex);
        skin *= 0.7 + 0.6 * pores;
        // the crease above the eye: a dark valley, then a lit fold
        float cz = above - 0.16 - 0.04 * tc * tc;
        float inSpan = 1.0 - smoothstep(0.9, 1.15, abs(t));
        skin *= mix(1.0, 0.1, (1.0 - smoothstep(0.0, 0.045, abs(cz))) * inSpan * float(top));
        skin += 0.3 * exp(-pow((cz + 0.065) * 20.0, 2.0)) * inSpan * float(top);
        if (abs(t) < 1.0) {
            if (top) {
                // the lid's lit margin, and the lashes: a dark line with strokes out of it
                skin += 0.24 * exp(-pow((above - 0.05) * 28.0, 2.0)) * (0.6 + 0.6 * tex);
                float lash = 1.0 - smoothstep(0.012, 0.03, above);
                float lean = above * (2.0 * tc);              // they lean out towards the corners
                float spikes = step(0.6, noise(vec2((t + lean) * 110.0, 0.5))) * (1.0 - smoothstep(0.03, 0.12 + 0.03 * noise(vec2(t * 40.0, 2.0)), above));
                skin *= 1.0 - max(lash, spikes) * (1.0 - smoothstep(0.92, 1.0, abs(t)));
            } else {
                skin += 0.2 * exp(-pow((below - 0.03) * 38.0, 2.0)) * (0.6 + 0.6 * tex);
                skin *= mix(0.3, 1.0, smoothstep(0.0, 0.012, below));
            }
        }
        skin *= 1.0 - smoothstep(0.35, 1.25, s);
        lum = skin;
        rd = 0.05 + 0.4 * smoothstep(0.5, 0.8, fbm(p * 3.0 + 9.0)) * (1.0 - smoothstep(0.1, 0.6, s));
    }

    // the dot: dark parts go sparse through the ordered dither (as scripts/yohaku-wall's dots do), lit ones
    // take one of a few ink levels; an unlit dot stays as the faint grid
    float v = clamp(lum * ink / 0.48, 0.0, 1.0);
    float th = bayer4(c);
    float lit = step(th * 0.32, v - 0.02);
    float level = lit * (0.22 + 0.78 * floor(v * 5.0 + th) / 5.0);
    vec3 col = mix(bone.rgb, red.rgb, clamp(rd, 0.0, 1.0));
    fragColor = vec4(max(col * level, bone.rgb * 0.045), 1.0) * qt_Opacity;
}
