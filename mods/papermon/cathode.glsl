// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
// Shared by the signal, gun, glass and display passes.

#ifdef GL_ES
precision highp float;
precision highp int;
#endif
// The ES retry uses two RGBA8 attachments for the same four signed
// binary16 values. Decode before interpolation, including between rows
// of the glass image. Scene, HUD and sprite snapshots stay ordinary SDR.
#ifdef CATHODE_PACKED
#define SIGNAL_IMAGE(name) extern highp Image name[2]
#define signalSize(t,lod) textureSize(t[0],lod)
#define signalFetch(t,p,lod) unpackSignal(t[0],t[1],p)
#define signalRow(t,uv) filterRow(t[0],t[1],uv)
#define signalSample(t,uv,lod) filterSignal(t[0],t[1],uv)
vec4 unpackSignal(highp Image hi, highp Image lo, ivec2 at)
{
    uvec4 h = uvec4(texelFetch(hi, at, 0) * 255.0 + 0.5);
    uvec4 l = uvec4(texelFetch(lo, at, 0) * 255.0 + 0.5);
    uvec4 bits = (h << 8u) | l;
    return vec4(unpackHalf2x16(bits.x | (bits.y << 16u)),
                unpackHalf2x16(bits.z | (bits.w << 16u)));
}
// Drive and phosphor reads are always centred vertically on one row.
vec4 filterRow(highp Image hi, highp Image lo, vec2 uv)
{
    ivec2 size = textureSize(hi, 0);
    float x = clamp(uv.x * float(size.x) - 0.5, 0.0, float(size.x - 1));
    ivec2 p = ivec2(x, uv.y * float(size.y));
    ivec2 q = ivec2(min(p.x + 1, size.x - 1), p.y);
    return mix(unpackSignal(hi, lo, p), unpackSignal(hi, lo, q), fract(x));
}
vec4 filterSignal(highp Image hi, highp Image lo, vec2 uv)
{
    vec2 size = vec2(textureSize(hi, 0));
    vec2 at = clamp(uv * size - 0.5, vec2(0.0), size - 1.0);
    ivec2 p = ivec2(at), q = min(p + 1, ivec2(size) - 1);
    vec2 f = fract(at);
    vec4 top = mix(unpackSignal(hi, lo, p), unpackSignal(hi, lo, ivec2(q.x,p.y)), f.x);
    vec4 bottom = mix(unpackSignal(hi, lo, ivec2(p.x,q.y)), unpackSignal(hi, lo, q), f.x);
    return mix(top, bottom, f.y);
}
#else
#define SIGNAL_IMAGE(name) extern highp Image name
#define signalSize textureSize
#define signalFetch texelFetch
#define signalRow(t,uv) textureLod(t,uv,0.0)
#define signalSample textureLod
#endif

extern highp vec2 pictureSize; // logical dots and scanlines, including the widescreen field
extern highp vec2 viewSize;    // physical output pixels
extern highp float elapsed;    // seconds since the previous crossing, negative on reset

const float PI = 3.14159265;
const float VIDEO_GAMMA = 2.2;      /* the guns' and the window's alike: a flat colour comes out as it went in */
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float luminance(vec3 c) { return dot(c, LUMA); }
vec3 to_light(vec3 v) { return pow(max(v, 0.0), vec3(VIDEO_GAMMA)); }

/* a spot's standard deviation for each gun driven to `drive` (0 to 1). Space
   charge widens it with current; the three share one supply and one focus
   voltage, so each also gives a little when the others are driven. A well kept
   set's focus holds at its brightest: past the middle tones the spot hardly
   opens further, so white, too, has a gap between its lines, with four fifths
   of their light. It could not be deeper in a window with no light above its
   white, which has none to give a line back what its gap takes: white and the
   full colours would lose more than the fiftieth or so they do. */
const float SPOT_LEAST = 0.00085;   /* 0.19 of a line of 224 */
const float SPOT_GROWS = 0.00118;
/* current to the power 0.92, near enough, at a third of the cost; and no more, soon after MOST */
const float MOST = 0.50;
/* The phosphor. Its glow, n, falls as dn/dt = -n/t - k n n: europium's
   red by the first term alone, the sulphide green and blue also by the second,
   so they lose a highlight fast and its last glow slowly. This is the exact
   answer after any time, so the refresh rate does not matter. */
const vec3 HOLDS = vec3(0.0042, 0.0044, 0.0039);    /* t, seconds */
const vec3 PAIRS = vec3(0.0, 2.0, 2.0);             /* k t */
vec3 left_after(vec3 n, float seconds)
{
    vec3 r = exp(-seconds / HOLDS);
    return n * r / (1.0 + n * PAIRS * (1.0 - r));
}

const float WIDE = 0.00048;             /* the video amplifiers' band, as a standard deviation along the line */
/* The tube's high voltage. Its supply is regulated, but not at once: a picture suddenly brighter draws more current than it is
   ready for, and until it has made up for that the beam is slower: it bends further, so the raster grows, and it focuses worse,
   so the spot does. Suddenly darker, the other way. cathode_glass.glsl keeps how far the supply is out, in parts of a white screen's
   whole load, in the alpha of its first texel, and the load itself in the next one's. What a set that was well kept leaves of
   a small change is nothing. */
const float RECOVERS = 0.16;            /* seconds */
const float RASTER_GROWS = 0.009;      /* of its size, at a white screen's load from nothing */
const float SPOT_SWELLS = 0.5;         /* of its width */
float supply_out(float kept) { return kept * smoothstep(0.02, 0.12, abs(kept)); }

/* A gun driven hard has more electrons in its beam than the lens can bring to one spot: some land close round it, in a flare that
   grows with the current. So a highlight blooms and a middle tone hardly does. The share of a dot's light that does, by the
   most any of its guns is driven to: its hue goes with it. */
const float FLARE = 0.09;
float flares(vec3 e) { float c = clamp(max(e.r, max(e.g, e.b)), 0.0, 1.0); return FLARE * 1.35 * c / (c + 0.35); }

/* What of a point's light the glass puts elsewhere (cathode_glass.glsl) */
const vec3 NEAR = vec3(0.028, 0.0264, 0.0296), FAR = vec3(0.012, 0.0111, 0.0129);     /* no more, or the black in and round small writing turns grey */
/* The trap (wave.frag, dots.frag, veil.frag): how far along the line it looks, a standard deviation: longer is narrower.
   A picture stretched wider is the same signal: it is as much wider on the screen. */
const float RINGS = 0.016;
const float DOT = 0.00521;              /* the widest dot a set is sent, a 256-dot line's at 4:3 */
/* What the trap may take of dots that alternate. A trap by itself takes every other dot wherever it is, and small writing with
   its strokes that close is run together. A good set has a comb as well, which holds each line against those beside it: what
   changes places from line to line, as a dither's dots do, is taken, however small it is; what stands in columns stays.
   opposed: how much of the wave of every other dot has turned over on a line one or two away, of this line's own. Of two rows
   of small letters it can be half.
   tall: how many lines the column goes on for. A set with a comb shows a waterfall or lamplight drawn in columns as columns;
   here those run together, as they were meant to, being taller than a letter's strokes. */
float combed(float opposed, float tall) { return max(smoothstep(0.55, 0.85, opposed), smoothstep(8.0, 16.0, tall)); }
const int TALLEST_LOOKED = 15;
float trap_stretch() { return clamp(viewSize.x / (viewSize.y * pictureSize.x * DOT), 1.0, 1.5); }

/* A dither as it is drawn: a section of the dots where two colours change places from dot to dot, along the line and from line to
   line. The trap above looks along a line, and at a section's edge, or where it is narrow, what it looks at is mostly not the
   section. But the dots themselves say where it is, to the dot, whatever its shape and however narrow it gets.

   A dot of the grid is alone, unlike all four beside it, with its own colour again across a corner and next but one. Many of
   them near each other, of the same two colours, are a dither, and every dot that belongs to it runs together to the full.
   Writing is not one: its strokes go on from dot to dot, and a slanted one, whose dots are alone, has no next but one.
   weave.frag marks the grid's dots, wave.frag and woven.frag count them, along the line and then from line to line, and dots.frag
   gives a section the dots at its edges; the veil pass does it for layer coverage. */
const ivec2 BESIDE[4] = ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
/* whether two colours are one, against the step to the other of a dither's two */
bool alike(vec3 a, vec3 b, float step_) { a -= b; return dot(a, a) < 0.25 * step_; }
/* what the passes after weave.frag read of a dot: its light, and in alpha 0 or which beside it is the grid's other colour */
#if defined(WAVE) || defined(WOVEN) || defined(DOTS)
SIGNAL_IMAGE(dots);
const int dot_ = 3;
vec4 at_dot(ivec2 p, ivec2 by) { return signalFetch(dots, clamp(p + by * ivec2(dot_, 1), ivec2(0), signalSize(dots, 0) - 1), 0); }
vec3 partner(ivec2 p, ivec2 by, float which) { return at_dot(p, by + ivec2(which < 1.5 ? -1 : which < 2.5 ? 1 : 0, which < 2.5 ? 0 : which < 3.5 ? -1 : 1)).rgb; }
/* whether dot e, so many along and lines down, is one of the grid of these two colours, either of them */
bool of_pair(ivec2 p, ivec2 by, vec4 e, vec3 one, vec3 other, float step_)
{
    if (e.a < 0.5)
        return false;
    bool first = alike(e.rgb, one, step_);
    return (first || alike(e.rgb, other, step_)) && alike(partner(p, by, e.a), first ? other : one, step_);
}
#endif
