// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
SIGNAL_IMAGE(drive);  // line samples with the dither correction applied
SIGNAL_IMAGE(before); // previous phosphor

/* What the beam leaves along each line, straight from what the console sent: a row for each line of the light that landed, and
   after them all a row for each of that light times how tall the spot was that brought it (in SPOT_LEASTs), so that both can
   be read between two samples.
   A line is worked out once here however many of the window's pixels it is tall (cathode_tube.glsl).

   Adjacent dots run together at their boundary according to their own light.
   Across it the spot has to be tall enough for white to come near
   to filling the gap to the next line within the brightness the window has. */
vec3 edge_(vec3 x)
{
    vec3 t = clamp(0.5 + x * float(1.0 / 4.472136), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

vec3 stays_(vec3 e)
{
    float c = clamp(max(e.r, max(e.g, e.b)), 0.0, 1.0);
    return e * (vec3(1.0 - NEAR - FAR) - float(FLARE * 1.35) * c / (c + 0.35));
}

vec3 spot_(vec3 drive)          /* in SPOT_LEASTs */
{
    vec3 c = clamp(drive + 0.22 * max(dot(drive, vec3(LUMA)) - drive, 0.0), 0.0, 1.2), q = c * c * float(1.0 / (MOST * MOST));
    c = c * (1.0305 - 0.0589 * c + 0.03069 / (c + 0.06)) * inversesqrt(sqrt(1.0 + q * q));
    return vec3(1.02, 0.97, 1.03) * (1.0 + float(SPOT_GROWS / SPOT_LEAST) * c);
}

/* a light as the target holds it, in 16 bits. By its bits: a compiler may take packHalf2x16 and back for nothing at all, and
   Mesa's does */
vec3 as_kept(vec3 v)
{
#ifdef GL_ES
    // Use native half conversion on mobile. The desktop bit rounding
    // path uses a 2^24 scale that cannot be represented in half precision.
    return vec3(unpackHalf2x16(packHalf2x16(v.xy)), unpackHalf2x16(packHalf2x16(v.zz)).x);
#else
    vec3 small = floor(v * 16777216.0 + 0.5) / 16777216.0, rounded = uintBitsToFloat((floatBitsToUint(v) + 0x1000u) & 0xFFFFE000u);
    return mix(rounded, small, lessThan(v, vec3(1.0 / 16384.0)));
#endif
}

/* what lands of the raster's samples, two to a read, each as much as lies between its own two edges, as of a dot: `reach`
   reads each way. The boundary a sample is near is with what lies most of a dot before it or after it, that many reads off too.
   A constant, so that the loops are none in the program made of them */
void samples(const int reach, vec2 size, float along, int n, float focus, float band, float shape, bool of_spot, inout vec3 landed, inout vec3 tall)
{
    float apart = shape / size.x;
    vec3 read[17];
    for (int k = 8 - 2 * reach; k <= 8 + 2 * reach; k++)
        read[k] = vec3(signalRow(drive, vec2(clamp(along + (2.0 * float(k - 8) + 0.5) / size.x, 0.5 / size.x, 1.0 - 0.5 / size.x), (float(n) + 0.5) / size.y)).rgb);
    float wider = float(focus), band_ = float(band * 1000000.0), apart_ = float(apart * 1000.0);
    for (int k = 8 - reach; k <= 8 + reach; k++) {
        float d = float(2.0 * float(k - 8) + 0.5);
        vec3 e = read[k], most = max(e, max(read[k - reach], read[k + reach])), wide = (1.0 + 0.6 * most / (most + 0.10)) * wider;
        vec3 narrow = apart_ * inversesqrt(wide * wide + band_);
        vec3 part = stays_(e) * (edge_((d + 1.0) * narrow) - edge_((d - 1.0) * narrow));
        landed += part;
        if (of_spot)
            tall += part * spot_(e);
    }
}

vec4 cathodePass(Image tex, vec2 coord)
{
    ivec2 p = ivec2(coord), row;
    int lines = int(love_ScreenSize.y) / 2, n = p.y % lines;
    bool of_spot = p.y >= lines;
    row = ivec2(p.x, n);
    float shape = viewSize.x / viewSize.y, along = (float(p.x) + 0.5) / love_ScreenSize.x, off = 2.0 * along - 1.0;
    float focus = 1.0 + 0.10 * off * off;                /* a little wider toward the sides */
    float pixel = 1.0 / viewSize.y;                        /* the window's, in heights: the spread is over its own width too */
    float band = WIDE * WIDE + pixel * pixel / 12.0;
    vec3 landed = vec3(0.0), tall = vec3(0.0);           /* tall: in SPOT_LEASTs */
    /* the scene has edges between dots: a sample is as good as a seventh or a tenth of one. Where they are wider fewer reach as far */
    vec2 size = vec2(signalSize(drive, 0));
    if (shape / size.x > 0.00065)
        samples(3, size, along, n, focus, band, shape, of_spot, landed, tall);
    else
        samples(4, size, along, n, focus, band, shape, of_spot, landed, tall);
    landed = as_kept(landed);
    tall = as_kept(tall);
    /* A picture's light already holds the tail of its own glow. Only what is left of a brighter one before it is
       seen, so a still picture is steady however unevenly the pictures come. The tail ends below the least light
       the window can show. */
    if (elapsed >= 0.0) {
        vec3 held = signalFetch(before, row, 0).rgb;
        vec3 glow = max(left_after(held, elapsed) - left_after(landed, elapsed) - 0.000004, 0.0);
        landed += glow;
        if (of_spot)
            tall += glow * signalFetch(before, p, 0).rgb / max(held, vec3(0.000001));
    }
    return vec4(of_spot ? tall : landed, 1.0);
}
