// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
SIGNAL_IMAGE(from);
#ifdef LOAD
// Reduce the same 64 by 48 samples one row per fragment. With two
// textures per sample, keeping the whole nested loop in the glass pass
// would require 24,576 fetches in each of the two supply fragments.
vec4 cathodePass(Image tex, vec2 coord)
{
    float row = 0.0;
    for (int x = 0; x < 64; x++)
        row += signalSample(from, vec2(float(x) + 0.5, coord.y) / vec2(64.0, 48.0), 0.0).a;
    float high = unpackHalf2x16(packHalf2x16(vec2(row))).x;
    return vec4(high, row - high, 0.0, 0.0);
}
#else
#ifdef CATHODE_PACKED
SIGNAL_IMAGE(rowLoads);
#endif
SIGNAL_IMAGE(before);    /* the sum's own, a picture ago: for the supply */
SIGNAL_IMAGE(near);

extern highp vec2 glassPass; // step, vertical axis
/* Light spread in the glass, in steps. glassPass.x says which:
   2     the light of each dot's place: the raster's samples in it, averaged
   0     one axis of a Gaussian, glassPass.y: 0 along the lines, 1 down them
   1     the sum, for cathode_tube.glsl to read with a cubic spline
   Near: light scattered in the phosphor powder and its aluminium backing, a dot or so: the spline is as wide as that.
   Far: light the faceplate's front reflects back at the phosphor. What meets it steeply mostly leaves; some is scattered on its
   way, and is the Gaussian. What meets it flatter than the critical angle, 41 degrees for glass, all comes back, and lands no
   nearer than 1.75 thicknesses of the glass from where it left: a faint ring round a bright spot, sharp inside and
   fading outward as the way gets longer and the tinted glass takes more. */
const float THICK = 0.025;          /* a 12 mm face on a 480 mm picture */
const float RING = 0.10;             /* of the far light: no more, or the black round a page of writing turns grey, and what is coloured beside white pales */
const int TAPS = 48;

/* the supply's two numbers (cathode.glsl) for texels 0 and 1 of the first row. The load is kept as less than nothing, which no
   target that was never drawn holds: what came before is then not known, and is taken to have been the same */
float supply(int which)
{
    float load = 0.0;
#ifdef CATHODE_PACKED
    for (int y = 0; y < 48; y++) {
        vec2 row = signalFetch(rowLoads, ivec2(0, y), 0).rg;
        load += row.r + row.g;
    }
#else
    for (int y = 0; y < 48; y++)
        for (int x = 0; x < 64; x++)
            load += signalSample(from, (vec2(x, y) + 0.5) / vec2(64.0, 48.0), 0.0).a;       /* all of the light, not what is spread */
#endif
    load /= 64.0 * 48.0;
    if (which == 1)
        return -load - 0.0625;
    if (elapsed < 0.0)
        return 0.0;
    float was = -signalFetch(before, ivec2(1, 0), 0).a - 0.0625;
    if (was < -0.03)
        return 0.0;
    float out_ = signalFetch(before, ivec2(0, 0), 0).a * exp(-elapsed / RECOVERS) + load - was;
    return abs(out_) < 0.002 ? 0.0 : clamp(out_, -1.0, 1.0);
}

vec4 cathodePass(Image tex, vec2 coord)
{
    vec4 result;
    ivec2 size = signalSize(from, 0), p = ivec2(coord);
    vec2 at = coord / love_ScreenSize.xy * vec2(size);
    float shape = viewSize.x / viewSize.y;
    vec3 sum = vec3(0.0);
    float weight = 0.0, load = 0.0;
    if (glassPass.x > 1.5) {
        float half_ = 0.5 * float(size.x) / love_ScreenSize.x;
        for (int n = int(at.x - half_); float(n) < at.x + half_ && n < size.x; n++) {
            float w = min(float(n) + 1.0, at.x + half_) - max(float(n), at.x - half_);
            vec3 c = signalFetch(from, ivec2(n, p.y), 0).rgb;
            sum += max(w, 0.0) * c;
            load += max(w, 0.0) * luminance(c) * flares(c);
            weight += max(w, 0.0);
        }
        /* and the share of it that flares: that of the samples, not of their mean */
        result = vec4(sum / weight, load / max(luminance(sum), 0.000001));
        return result;
    }
    if (glassPass.x > 0.5) {
        vec2 low = 0.5 / vec2(size), here = coord / love_ScreenSize.xy;
        for (int k = 0; k < TAPS; k++) {
            /* where the light that comes back lands, as often as it does: Lambert's law, the square of the way, and glass that
               passes 0.55 of what goes straight through */
            float some = -log(1.0 - (float(k) + 0.5) / float(TAPS)), far = 2.0 * THICK * (0.873 + 0.475 * some);
            float turn = 2.39996323 * float(k);
            sum += signalSample(from, clamp(here + far * vec2(cos(turn) / shape, sin(turn)), low, 1.0 - low), 0.0).rgb;
        }
        sum = mix(signalFetch(from, p, 0).rgb, sum / float(TAPS), RING);
        result = vec4(sum + NEAR * signalFetch(near, p, 0).rgb, p.y == 0 && p.x < 2 ? supply(p.x) : 1.0);
        return result;
    }
    bool down = glassPass.y > 0.5;
    float texel = down ? 1.0 / float(size.y) : shape / float(size.x);
    float wide = 0.0095 / texel, stride = max(1.0, ceil(wide * 3.0 / 12.0));
    float middle = down ? at.y : at.x;
    int across = int(down ? at.x : at.y), end = (down ? size.y : size.x) - 1;
    for (int k = -12; k <= 12; k++) {
        float place = floor(middle) + float(k) * stride, d = (place + 0.5 - middle) / wide;
        int n = clamp(int(place), 0, end);
        vec4 c = signalFetch(from, down ? ivec2(across, n) : ivec2(n, across), 0);
        if (!down)
            c = vec4(c.rgb * (FAR + c.a), luminance(c.rgb));
        float w = exp(-0.5 * d * d);
        sum += w * c.rgb;
        load += w * c.a;
        weight += w;
    }
    return vec4(sum, load) / weight;
}
#endif
