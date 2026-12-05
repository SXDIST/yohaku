#version 440
// A glyph written with a brush (components/Iroha): it shows from the top left to the bottom right, as a stroke
// is drawn, up to `edge` (0..1), and its front is not a line but ink soaking into paper: soft (`feather`) and
// ragged by a value noise of its own (`seed`, so no two glyphs bleed alike). Behind the wet ink a glow
// (`heat`, 0..1): the glyph blurred over two rings of taps, so no blur pass or layer of its own is needed.
// The source has room around the glyph for the glow (Iroha pads it).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float edge;        // 0..1
    float feather;     // width of the soft front, in the same units as the stroke's way (about 0..1)
    float seed;
    float heat;        // 0..1
    vec2 texel;        // 1 / the source's size in pixels
    float radius;      // the glow's reach, in pixels
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// how much of the glyph shows at uv with the front at `e`
float shown(vec2 uv, float e, float bleed) {
    float d = uv.x * 0.62 + uv.y * 0.38 + (noise(uv * 9.0 + vec2(seed, seed * 1.7)) - 0.5) * bleed;
    return 1.0 - smoothstep(e - feather, e, d);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float bleed = 0.22;
    // the front moves so that at 0 nothing shows and at 1 all of it does
    float e = mix(-0.5 * bleed, 1.0 + 0.5 * bleed + feather, edge);
    vec4 ink = texture(source, uv) * shown(uv, e, bleed);

    vec4 glow = vec4(0.0);
    if (heat > 0.001) {
        // eight taps on a ring at half the reach, eight on one at the whole, turned against each other
        for (int i = 0; i < 8; i++) {
            float a = float(i) * 0.785398;
            vec2 o = vec2(cos(a), sin(a)) * texel * radius;
            vec2 o2 = vec2(cos(a + 0.392699), sin(a + 0.392699)) * texel * radius;
            glow += texture(source, uv + o * 0.5) * 0.6 + texture(source, uv + o2) * 0.4;
        }
        glow = glow / 8.0 * heat * 0.75 * shown(uv, e + feather, bleed);
    }
    fragColor = min(ink + glow, vec4(1.0)) * qt_Opacity;
}
