// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
// The SDR host supplies a canvas in display voltage. Only these passes
// run at physical output resolution. Scanned frames store linear light.
vec4 displayVoltage(vec3 light, vec2 coord)
{
    vec3 shown = pow(max(light, 0.0), vec3(1.0 / VIDEO_GAMMA));
    float grain = fract(52.9829189 * fract(dot(floor(coord), vec2(0.06711056, 0.00583715)))) - 0.5;
    return vec4(shown + grain / 255.0 * smoothstep(0.004, 0.02, shown), 1.0);
}

#ifdef SCAN
extern highp Image tube_was;
extern highp Image tube_now;
extern highp vec2 crossing;
/* The beam crosses the screen from the top while the display shows several
   refreshes, so that what moves is seen for less long and stays sharp to an
   eye that follows it. A point gives all the light of its picture, as it
   would have held it, in one burst from when the beam reaches it, as bright
   as the window can: a dim point's is short, and one as bright as that never
   goes out. Nothing is lost, and the three guns' bursts are of one length,
   so the hue is the same all through. Times are in crossings, 0 when this one
   began; the refresh lasts from crossing.x to crossing.y.

   The idea of giving each point its light as early as it can be given, and
   carrying what is left into the next refresh, is Mark Rejhon's (Blur
   Busters) and Timothy Lottes's: blurbusters.com/crt. */
vec3 burst(vec3 l, float most, float from)
{
    float lasts = max(max(l.r, max(l.g, l.b)) / most, 0.000001);
    return l * float(max(min(crossing.y, from + lasts) - max(crossing.x, from), 0.0) / (lasts * (crossing.y - crossing.x)));
}

vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    float reached = coord.y / viewSize.y;
    vec3 sum = vec3(0.0);
    if (crossing.y > reached)
        sum = burst(texelFetch(tube_now, ivec2(coord), 0).rgb, 1.0, reached);
    if (crossing.x < reached) {
        vec3 l = texelFetch(tube_was, ivec2(coord), 0).rgb;
        sum += burst(l, 1.0, reached - 1.0) + burst(l, 1.0, reached - 2.0);
    }
    return displayVoltage(min(sum, 1.0), coord);
}

#else
extern highp Image phosphor;     /* filtered: along the line only, read at a line's middle */
extern highp Image glass;        /* filtered */
extern bool hasCards;
extern highp Image cards;
extern highp Image scene;
extern highp Image surface;

/* how much of a pattern of `freq` cycles a pixel these pixels can show: all of it to about four pixels a
   cycle, none by two and a half, so it is gone before it could beat with them */
float shows(float freq) { return 1.0 - smoothstep(0.24, 0.42, freq); }

/* The slot mask, as the Fourier series of its lattice: a triad of red, green
   and blue slots, each next triad half a slot lower. Every term is a wave with
   no mean, so the light is moved and never lost; each is left out on its own
   once the pixels cannot hold it. A slot's lit part widens and lengthens as
   it is driven, but never closes on the next: the matrix between them is there at
   full white too, which gives up a hundredth or two of its light for it. On a display
   that can go brighter than that (`above`, of its white) the slots stay
   narrower and their contrast is greater: the light and the colour are the
   same, in brighter phosphor with darker matrix between. */
const float TRIADS = 430.0;         /* to a picture height: 0.95 mm on a 27 inch set, 1.1 on a 32 */
const float SLOTS = 2.5;            /* to a scanline of 224: a slot is about as tall as a triad is wide */
const float WIDEST = 0.76, TALLEST = 0.90;     /* the most of a slot that is lit: the matrix round it is there at any brightness */
const float DEPTH = 0.21;           /* how much of the bare mask's contrast is left at a viewer's distance */
const float GLOW_SHOWS = 2.0;       /* how much more of it, of DEPTH, is seen in the light the glass spreads */
vec3 slots(vec2 at, vec3 lit, float height, float row, float above)
{
    float fx = TRIADS / height, fy = SLOTS / row;
    vec3 drive = clamp(lit * float(1.0 / (0.9 * min(above, 2.2))), 0.0, 1.0);
    vec3 wide = min(0.30 + 0.70 * pow(drive, vec3(0.8)), float(WIDEST)), tall = min(0.70 + 0.30 * drive, float(TALLEST));
    /* what the pixels cannot hold of it is not worked out. Every wave is a multiple of one of three angles: half the triads' (the
       guns' a sixth of a turn apart), so a sine and a cosine give them all. The others are half of each lit part's width and its
       height, whose sinc(n w) = sin(n PI w) / (n PI w) is a short polynomial in w w here, right to a part in four hundred */
    float bar = float(shows(fx)), bar2 = float(shows(2.0 * fx)), end = float(shows(length(vec2(0.5 * fx, fy)))), end3 = float(shows(length(vec2(1.5 * fx, fy)))), bridge = float(shows(2.0 * fy));
    if (max(bar, end) <= 0.0)
        return vec3(0.0);
    float turn = PI * at.x * fx;
    vec3 half_ = float(cos(turn)) * vec3(0.5, 1.0, 0.5) + float(sin(turn)) * vec3(-0.8660254, 0.0, 0.8660254);     /* cos(x / 2) */
    vec3 whole = 2.0 * half_ * half_ - 1.0, w = wide * wide;
    vec3 sum = 2.0 * bar * (0.99632 + w * (-1.59649 + w * 0.63870)) * whole;
    if (bar2 > 0.0)
        sum += 2.0 * bar2 * (0.97487 + w * (-6.12695 + w * (10.31624 - w * 5.64699))) * (2.0 * whole * whole - 1.0);
    if (max(end, bridge) > 0.0) {
        float cy = float(cos(2.0 * PI * at.y * fy));
        vec3 t = tall * tall;
        sum += 4.0 * (0.96195 + t * (-1.45790 + t * 0.50050)) * cy * (end * (0.99994 + w * (-0.41040 + w * 0.04782)) * half_
                                        + end3 * (0.99685 + w * (-3.64516 + w * (3.78775 - w * 1.42280))) * half_ * (4.0 * half_ * half_ - 3.0));
        sum += 2.0 * bridge * (0.58398 + t * (-3.73039 + t * (5.38644 - t * 2.25894))) * (2.0 * cy * cy - 1.0);
    }
    return float(DEPTH + 0.07 * min(above - 1.0, 2.0)) * sum;
}

/* row n of what the beam left (cathode_gun.glsl), at `along` it: a line's light in the first half of its rows, that light times the spot's
   height in the second */
vec3 beam_at(float along, int n)
{
    vec2 at = vec2(along, (float(n) + 0.5) / float(textureSize(phosphor, 0).y));
    return textureLod(phosphor, at, 0.0).rgb;
}

/* the glass between its texels, smooth: a cubic B-spline, in four filtered reads */
vec3 through_glass(vec2 uv)
{
    vec2 size = vec2(textureSize(glass, 0)), at = uv * size - 0.5, i = floor(at), f = at - i;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = 2.0 / 3.0 - 0.5 * f * f * (2.0 - f);
    vec2 w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3;
    vec2 a = w0 + w1, b = w2 + w3, low = 0.5 / size;
    vec2 p = clamp((i - 0.5 + w1 / a) / size, low, 1.0 - low), q = clamp((i + 1.5 + w3 / b) / size, low, 1.0 - low);
    return a.y * (a.x * textureLod(glass, p, 0.0).rgb + b.x * textureLod(glass, vec2(q.x, p.y), 0.0).rgb)
         + b.y * (a.x * textureLod(glass, vec2(p.x, q.y), 0.0).rgb + b.x * textureLod(glass, q, 0.0).rgb);
}

/* A line's light at d lines from its middle, for each of e, the line's own: a normal distribution of 1 / narrow. A bright line's
   middle would be brighter than the window can show. Cut off there it would be a duller line than the same one between two
   rows of dots, and white would pulse as it scrolls. So what is over goes to its shoulders: the middle is flat and the sides
   are steeper, and there is still a gap to the next line. Where the lines meet that costs white and the full colours a little:
   with the matrix (slots) they have about 250 of 255 left. */
const float STEEPER = 0.9;          /* how much, for each part of the window's most that the middle is over it */
vec3 lines_light(vec3 e, float d, vec3 narrow, vec3 above)
{
    vec3 peak = 0.39894228 * e * narrow / above, over = max(peak - 1.0, 0.0);
    vec3 steep = 1.0 + float(STEEPER) * over, x = min(peak * steep - 1.0, 0.7);
    x = max(x, 0.0);
    /* so much higher the distribution has to be for what is left of it under the window's most to be all of the light */
    vec3 up = 1.0 + x * (0.243 + x * (1.089 + x * 1.638));
    narrow *= steep;
    vec3 far = d * narrow;
    vec3 light = 0.39894228 * narrow * up * exp(-0.5 * far * far);
    return min(light, above / max(e, vec3(0.0001)));
}

/* What the gaps, the lines' and the slots', cost a gun is near enough this share of its light, by how hard it is driven. A pale
   colour's strongest gun alone would lose it, and the colour some of its strength: so all three give up the strongest one's share, and it keeps it.
   cost: for a gun near its most, by what of either the pixels can show. */
vec3 one_share(vec3 e, vec3 above, float cost)
{
    vec3 near = max(e / above - 0.74, 0.0), left_ = 1.0 - cost * near * near;
    return e * min(left_.r, min(left_.g, left_.b)) / left_;
}

/* the light of the picture on the tube at a point of it, `at` in pixels.
   reach: how many lines above and below are looked at. A constant, so that the loops are none in the program made of them */
vec3 tube(const int reach, vec2 at, vec4 view, float above, vec3 glow)
{
    /* the raster as large as the supply has it now; the slots are the mask's, and stay */
    float out_ = supply_out(texelFetch(glass, ivec2(0, 0), 0).a);
    vec2 on_mask = at;
    at = (at - 0.5 * view.zw) / (1.0 + RASTER_GROWS * out_) + 0.5 * view.zw;
    float count = pictureSize.y, pitch = view.w / count;     /* a scanline in pixels */
    float along = clamp(at.x / view.z, 0.5 / float(textureSize(phosphor, 0).x), 1.0 - 0.5 / float(textureSize(phosphor, 0).x));
    float line = at.y / pitch, middle = floor(line), half_pixel = 0.5 / pitch;
    vec2 off = 2.0 * at / view.zw - 1.0;
    float focus = (1.0 + 0.07 * dot(off, off)) * (1.0 + SPOT_SWELLS * max(out_, -0.3));
    /* where the lines are too fine for the pixels, a plain smooth blend of them takes the beams' place */
    float beams = shows(1.0 / pitch);
    float tight = 1.0 - 0.15 * clamp(above - 1.0, 0.0, 1.0);    /* light above white lets white itself have its lines */
    /* the brightest a line can be here: what the glass brings lies on it, and has to fit under the window's most as well */
    vec3 room = max(float(above) - glow, float(0.5 * above));
    vec3 lit = vec3(0.0);
    // Keep the spot at least as wide in scanlines as on the 224-line set.
    // The handhelds only have 144 or 160 lines. A narrower spot would
    // saturate the SDR output long before it could deliver white.
    float size_ = focus * tight * SPOT_LEAST * max(224.0, count);
    float thin = half_pixel * half_pixel / 3.0;
    float cost = 0.58 * beams + 0.30 * shows(TRIADS / view.w);
    vec3 landed[7];
    vec3 all = glow;
    for (int k = -reach; k <= reach; k++) {
        /* the raster runs on past the picture's edge, as a set's does behind its frame */
        landed[k + reach] = vec3(beam_at(along, int(clamp(middle + float(k), 0.0, count - 1.0))));
        all += landed[k + reach];
    }
    /* Nothing lands here. In a picture that is all black it is worked out like any other: a GPU that saves power slows down for one
       that costs less, and takes half a second to speed up, so the busy picture a fade gives way to would be late. The load of the
       whole picture is in the glass's second texel (cathode_glass.glsl) */
    if (max(all.r, max(all.g, all.b)) <= 0.0 && -texelFetch(glass, ivec2(1, 0), 0).a - 0.0625 > 0.0005)
        return vec3(0.0);
    for (int k = -reach; k <= reach; k++) {
        float n = middle + float(k), d = line - (n + 0.5), s = abs(d);
        int row = int(clamp(n, 0.0, count - 1.0));
        vec3 e = landed[k + reach], tall = vec3(beam_at(along, row + int(count))) / max(e, vec3(0.0001));
        /* the spot over this pixel's own height too, its area kept: half the width is half the line and twice the peak */
        tall = clamp(tall, 0.9, 3.0) * size_;
        vec3 narrow = inversesqrt(tall * tall + thin);
        vec3 beam = lines_light(e, float(d), narrow, room);
        e = one_share(e, room, cost);
        float blend = float(s < 0.5 ? 0.75 - s * s : s < 1.5 ? 0.5 * (1.5 - s) * (1.5 - s) : 0.0);
        lit += e * mix(vec3(blend), beam, beams);
    }
    // At survey zoom an entire feature can be narrower than the beam.
    // Recover edges at the display pixel, except where the signal passes
    // identified a dither or a card already contributed to the beam.
    vec2 uv = at / view.zw;
    vec4 signal = textureLod(scene, uv, 0.0);
    vec4 card = hasCards ? textureLod(cards, uv, 0.0) : vec4(0.0);
    float beam = clamp(luminance(lit) / max(luminance(landed[reach]), 0.005), 0.0, 2.0);
    if (signal.a > 0.0 && card.a == 0.0) {
        vec3 image = to_light(textureLod(surface, uv, 0.0).rgb);
        vec3 fine = image * (1.0 - NEAR - FAR - flares(image));
        vec3 edge = max(abs(image - signal.rgb), abs(fine - landed[reach]));
        float weight = signal.a * smoothstep(0.003, 0.055, max(edge.r, max(edge.g, edge.b)));
        lit = mix(lit, fine * mix(1.0, beam, 0.4), 0.94 * weight);
    }
    // The HD cards contain strokes thinner than a handheld scanline.
    // LAID supplies their beam, bloom and glass light. Resolve their fine
    // detail from the premultiplied layer at the actual display pixel,
    // retaining part of the local beam contrast even on tiny lettering.
    if (card.a > 0.0) {
        vec3 base = pow(max(signal.rgb, 0.0), vec3(1.0 / VIDEO_GAMMA));
        vec3 detail = to_light(base * (1.0 - card.a) + card.rgb);
        detail *= 1.0 - NEAR - FAR - flares(detail);
        lit = mix(lit, detail * mix(1.0, beam, 0.25), 0.95 * smoothstep(0.25, 0.85, card.a));
    }
    float row = view.w / 224.0;
    if (pictureSize.y <= 300.0)
        row = view.w / pictureSize.y;
    /* what the glass brings is seen by the phosphor it lands on, each gun's by its own; the matrix between takes it. It is dim, so
       it lights the middle of each slot alone, and nothing brighter beside it hides that */
    vec3 pattern = slots(vec2(on_mask.x - 0.5 * view.z, on_mask.y), (lit + glow) * float(above) / (room + glow), view.w, row, above);
    return clamp(lit * (1.0 + pattern) + glow * max(1.0 + float(GLOW_SHOWS) * pattern, 0.0), 0.0, float(above));
}

/* white's spot is under half a line of 224: a line and a half off nothing of it is left. Finer lines overlap more */
vec3 tube(vec2 at, vec4 view, float above)
{
    vec3 glow = vec3(through_glass(at / view.zw));
    return pictureSize.y > 300.0 ? tube(3, at, view, above, glow) : tube(1, at, view, above, glow);
}

vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    vec3 light = tube(coord, vec4(0.0, 0.0, viewSize), 1.0);
#ifdef BEAM
    return vec4(light, 1.0);
#else
    return displayVoltage(light, coord);
#endif
}
#endif
