// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
// Preserve the horizontal detail of the HD field, averaging the rows
// straddling a scanline in light. A whole native dot stays one colour.
#ifdef LINES
extern highp Image picture;
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    ivec2 size = textureSize(picture, 0);
    float pitch = float(size.y) / pictureSize.y;
    int rows = clamp(int(ceil(pitch)), 1, 12);
    int x = min(int(coord.x * float(size.x) / love_ScreenSize.x), size.x - 1);
    vec3 sum = vec3(0.0);
    float weight = 0.0;
    for (int k = 0; k < rows; k++) {
        float offset = (float(k) + 0.5) / float(rows) - 0.5;
        int y = clamp(int((coord.y + offset) * pitch), 0, size.y - 1);
        float w = 1.0 - smoothstep(0.24, 0.5, abs(offset));
        vec3 c = texelFetch(picture, ivec2(x, y), 0).rgb;
        sum += w * c * c;
        weight += w;
    }
    return vec4(to_light(sqrt(sum / weight)), 1.0);
}

#elif defined(LAID)
// The cards use premultiplied display colours. Composite each covered
// row over the filtered scene in voltage, then average the resulting light.
extern highp Image drive;
extern highp Image overlay;
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    ivec2 size = textureSize(overlay, 0);
    vec3 e = texelFetch(drive, ivec2(coord), 0).rgb;
    float pitch = float(size.y) / pictureSize.y;
    int rows = clamp(int(ceil(pitch)), 1, 12);
    int x = min(int(coord.x * float(size.x) / love_ScreenSize.x), size.x - 1);
    vec3 sum = vec3(0.0), voltage = vec3(0.0);
    bool covered = false;
    for (int k = 0; k < rows; k++) {
        float by = (float(k) + 0.5) / float(rows);
        int y = min(int((floor(coord.y) + by) * pitch), size.y - 1);
        vec4 o = texelFetch(overlay, ivec2(x, y), 0);
        if (o.a > 0.0) {
            if (!covered)
                voltage = pow(max(e, 0.0), vec3(1.0 / VIDEO_GAMMA));
            covered = true;
            sum += to_light(voltage * (1.0 - o.a) + o.rgb);
        } else {
            sum += e;
        }
    }
    return vec4(covered ? sum / float(rows) : e, 1.0);
}

#elif defined(WEAVE)
extern highp Image lines;        /* the lines' light, on the raster */

/* The light of each dot (three samples to one), and in alpha whether it is one of a dither's grid: 0, or which of
   the four beside it is of the grid's other colour, 1 to 4. */
vec3 pick(ivec2 at)
{
    ivec2 from = textureSize(lines, 0), grid = ivec2(love_ScreenSize.xy);
    at = clamp(at, ivec2(0), grid - 1);
    return texelFetch(lines, ivec2(from.x == grid.x ? at.x : int((float(at.x) + 0.5) * float(from.x) / float(grid.x)), at.y), 0).rgb;
}

bool same(vec3 a, vec3 b) { a -= b; return dot(a, a) < 0.0000001; }
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    vec4 result;
    ivec2 p = ivec2(coord), dot_ = ivec2(3, 1);
    vec3 here = pick(p), beside[4];
    result = vec4(here, 0.0);
    int k, j;
    for (k = 0; k < 4; k++) {
        beside[k] = pick(p + BESIDE[k] * dot_);
        if (same(here, beside[k]))
            return result;         /* it goes on that way, as nearly everywhere */
    }
    for (k = 0; k < 4; k++) {
        vec3 d = here - beside[k];
        float step_ = dot(d, d);
        bool alone = true, next = false, corner = false;
        for (j = 0; j < 4; j++)
            alone = alone && !alike(beside[j], here, step_);
        if (!alone)
            continue;
        for (j = 0; j < 4 && !next; j++)
            next = alike(beside[j], beside[k], step_) && alike(pick(p + 2 * BESIDE[j] * dot_), here, step_);
        for (j = 0; j < 4 && next && !corner; j++)
            corner = alike(pick(p + ivec2((j & 1) * 2 - 1, (j & 2) - 1) * dot_), here, step_);
        if (corner) {
            result.a = float(k + 1);
            return result;
        }
    }
    return result;
}

#elif defined(WAVE)


/* The wave of every other dot about each, as it stands there: what of the line alternates from dot to dot, as far to both sides
   as the trap looks (cathode.glsl RINGS), less what its light as a whole would make of it.
   In alpha, for a dot of a dither's grid, how many of the same grid there are on the line, to eight dots away. */
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    ivec2 p = ivec2(coord);
    vec4 here = texelFetch(dots, p, 0);
    vec3 other = here.a > 0.5 ? partner(p, ivec2(0), here.a) : vec3(0.0), across = here.rgb - other;
    float step_ = dot(across, across);
    vec3 band = vec3(0.0), about = vec3(0.0);
    float grid = 0.0, sum = 0.0, skew = 0.0, apart = viewSize.x / (viewSize.y * pictureSize.x) / (RINGS * trap_stretch());
    for (int k = -9; k <= 9; k++) {
        vec4 e = at_dot(p, ivec2(k, 0));
        if (here.a > 0.5 && abs(k) <= 8 && of_pair(p, ivec2(k, 0), e, here.rgb, other, step_))
            grid += 1.0;
        float w = exp(-0.5 * float(k * k) * apart * apart), turn = (k & 1) == 0 ? w : -w;
        sum += w;
        skew += turn;
        band += turn * e.rgb;
        about += w * e.rgb;
    }
    return vec4((band - about * (skew / sum)) / sum, grid);
}

#elif defined(WOVEN)
extern highp Image waves;    /* WAVE's: its alpha */

/* How surely each dot of a grid is of a dither: by how many of the same grid there are about it, on its own line and on six above
   and six below. A section is followed from line to line, however it leans, from a dot of it to one two along at most. Alpha: 0 none, 1 surely. */
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    vec4 result;
    ivec2 p = ivec2(coord);
    vec4 here = texelFetch(dots, p, 0);
    result = vec4(0.0);
    if (here.a < 0.5)
        return result;
    vec3 other = partner(p, ivec2(0), here.a), across = here.rgb - other;
    float step_ = dot(across, across), many = texelFetch(waves, p, 0).a;
    for (int way = -1; way <= 1 && many < 10.0; way += 2) {
        int along = 0, missed = 0;
        for (int k = 1; k <= 6 && missed < 3 && many < 10.0; k++) {
            missed++;
            for (int j = 0; j < 5; j++) {
                ivec2 by = ivec2(along + ((j & 1) == 0 ? j / 2 : -(j + 1) / 2), k * way);
                if (of_pair(p, by, at_dot(p, by), here.rgb, other, step_)) {
                    ivec2 at = clamp(p + by * ivec2(dot_, 1), ivec2(0), textureSize(waves, 0) - 1);
                    many += texelFetch(waves, at, 0).a;
                    along = by.x;
                    missed = 0;
                    break;
                }
            }
        }
    }
    return vec4(0.0, 0.0, 0.0, smoothstep(5.0, 10.0, many));
}

#elif defined(DOTS)
extern highp Image waves;    /* the wave of every other dot about each (WAVE) */
extern highp Image sure;     /* how surely a dot of a grid is of a dither (WOVEN) */

/* What each dot drives the guns with: nothing is enlarged and nothing is blurred. The beam's shape comes after
   (cathode_gun.glsl, cathode_tube.glsl).

   All three guns pass about 8 MHz (3 dB), as a good set's do from its component sockets: a narrower band
   for colour, which composite video and S-Video have, would dull every small
   coloured thing. That is a Gaussian, and part of the beam's width along the line (cathode_gun.glsl).

   A composite set also has a trap, to keep the colour signal at 3.58 MHz out of
   the brightness, and it takes with it whatever detail alternates about as
   fast. Every other column lit does, so games drew waterfalls, shadows and
   lamplight that way and let the set make them see-through. The trap here is
   for that: a narrow one, set to every other dot of the picture's own lines
   (2.7 MHz for 256 dots, 3.4 for 320) where a set's stands at the colour
   signal, and on all three guns alike so it mixes colours and never tints them.
   A set's comb then says how much of that it may take (cathode.glsl combed), and it
   is the same everywhere on the screen, whatever is drawn there. A letter's
   strokes are spread over many frequencies, so a narrow trap leaves them most
   of themselves: the narrower, the more, and the further into a striped area
   before its columns are gone. A narrow trap also rings: beside a strong edge
   it would draw faint columns that no one sent. So it takes no more from a
   place than stands out there from the dots on both its sides, which is all of
   a stripe, and nothing beside an edge.

   It runs on the light the voltages make, where a set has it on the
   voltages: there each edge of a strong colour would lose light. */
/* what stands out at a dot from the dots on both its sides, halved */
vec3 stands(vec3 here, vec3 left, vec3 right)
{
    left = here - left;
    right = here - right;
    return 0.5 * (max(min(left, right), 0.0) + min(max(left, right), 0.0));
}

bool goes_on(ivec2 p, int down, vec3 out_)
{
    return dot(stands(at_dot(p, ivec2(0, down)).rgb, at_dot(p, ivec2(-1, down)).rgb, at_dot(p, ivec2(1, down)).rgb), out_) > 0.25 * dot(out_, out_);
}

bool same(vec3 a, vec3 b) { a -= b; return dot(a, a) < 0.0000001; }
vec3 trapped(ivec2 p, vec3 here, vec3 out_, inout float confidence)
{
    vec3 mine = texelFetch(waves, p, 0).rgb, taken = clamp(mine, min(out_, 0.0), max(out_, 0.0));
    if (dot(taken, taken) < 0.00000001)
        return here;
    // At high zoom a solid stripe just under two dots wide can straddle
    // both neighbours at a single sample. A real alternating dot spans
    // three samples. Require the contrast to persist on at least one side
    // before suppressing the HD edge at this sample.
    ivec2 last = textureSize(dots, 0) - 1;
    ivec2 left = max(p - ivec2(1, 0), ivec2(0)), right = min(p + ivec2(1, 0), last);
    if (!goes_on(left, 0, out_) && !goes_on(right, 0, out_))
        return here;
    float opposed = 0.0, own = max(dot(mine, mine), 0.00000001);
    int lines = textureSize(waves, 0).y - 1;
    for (int k = -2; k <= 2; k++)
        if (k != 0)
            opposed = max(opposed, -dot(mine, texelFetch(waves, ivec2(p.x, clamp(p.y + k, 0, lines)), 0).rgb) / own);
    float tall = 1.0;
    if (opposed < 0.85) {
        /* a column of every other line's dots is one as well */
        int by = goes_on(p, -1, out_) || goes_on(p, 1, out_) ? 1 : 2;
        for (int way = -by; way <= by; way += 2 * by)
            for (int k = way; abs(k) <= TALLEST_LOOKED && tall < 16.0 && goes_on(p, k, out_); k += way)
                tall += float(by);
    }
    // The trap can take a little light from an isolated sprite stroke.
    // Only sustained columns and verified checkerboards should also
    // replace its full-resolution edge in the display pass.
    confidence = smoothstep(8.0, 16.0, tall);
    return here - combed(opposed, tall) * taken;
}

float sure_at(ivec2 p, ivec2 by) { return texelFetch(sure, clamp(p + by * ivec2(dot_, 1), ivec2(0), textureSize(sure, 0) - 1), 0).a; }
/* how surely a dither has a dot of these two colours in one place beside this one */
float joins(ivec2 p, ivec2 by, float known, vec3 one, vec3 other, float step_)
{
    return known > 0.0 && of_pair(p, by, at_dot(p, by), one, other, step_) ? known : 0.0;
}

/* xyz: how far this dot is from the mean of a dither's two colours; w: how surely it is of one. The grid's own dots are; so is
   one at a section's edge that is alone, and a gap in it with the other colour on three sides */
vec4 woven(ivec2 p, vec4 here, vec4 beside[4])
{
    vec4 near = vec4(sure_at(p, BESIDE[0]), sure_at(p, BESIDE[1]), sure_at(p, BESIDE[2]), sure_at(p, BESIDE[3]));
    vec4 next = vec4(sure_at(p, 2 * BESIDE[0]), sure_at(p, 2 * BESIDE[1]), sure_at(p, 2 * BESIDE[2]), sure_at(p, 2 * BESIDE[3]));
    vec4 corner = vec4(sure_at(p, ivec2(-1, -1)), sure_at(p, ivec2(1, -1)), sure_at(p, ivec2(-1, 1)), sure_at(p, ivec2(1, 1)));
    float own = here.a > 0.5 ? texelFetch(sure, p, 0).a : 0.0;
    vec4 most = max(near, max(next, corner)), best = vec4(0.0);
    if (max(own, max(max(most.x, most.y), max(most.z, most.w))) <= 0.0)
        return best;
    for (int k = 0; k < 4 && best.w < 1.0; k++) {
        /* with the colour on this side of it for the other one */
        vec3 other = beside[k].rgb, d = here.rgb - other;
        float step_ = dot(d, d);
        if (step_ < 0.0000001)
            continue;
        bvec4 unlike = bvec4(!alike(beside[0].rgb, here.rgb, step_), !alike(beside[1].rgb, here.rgb, step_), !alike(beside[2].rgb, here.rgb, step_), !alike(beside[3].rgb, here.rgb, step_));
        vec4 is_other = vec4(alike(beside[0].rgb, other, step_), alike(beside[1].rgb, other, step_), alike(beside[2].rgb, other, step_), alike(beside[3].rgb, other, step_));
        float n = dot(is_other, vec4(1.0));
        if (!all(unlike) && n < 3.0)
            continue;
        vec3 others = (is_other.x * beside[0].rgb + is_other.y * beside[1].rgb + is_other.z * beside[2].rgb + is_other.w * beside[3].rgb) / n;
        float w = own > 0.0 && alike(partner(p, ivec2(0), here.a), others, step_) ? own : 0.0;
        for (int j = 0; j < 4 && w < 1.0; j++) {
            w = max(w, joins(p, BESIDE[j], near[j], others, here.rgb, step_));
            w = max(w, joins(p, ivec2((j & 1) * 2 - 1, (j & 2) - 1), corner[j], here.rgb, others, step_));
            w = max(w, joins(p, 2 * BESIDE[j], next[j], here.rgb, others, step_));
        }
        if (w > best.w)
            best = vec4(0.5 * (here.rgb - others), w);
    }
    return best;
}

vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    vec4 result;
    ivec2 p = ivec2(coord);
    vec4 self = texelFetch(dots, p, 0);
    vec3 here = self.rgb;
    result = vec4(here, 0.0);
    vec4 beside[4];
    beside[0] = at_dot(p, BESIDE[0]);
    beside[1] = at_dot(p, BESIDE[1]);
    if (same(here, beside[0].rgb) && same(here, beside[1].rgb))
        return result;         /* it alternates with neither beside it, as nearly everywhere */
    beside[2] = at_dot(p, BESIDE[2]);
    beside[3] = at_dot(p, BESIDE[3]);
    vec4 weave = vec4(0.0);
    if (!same(here, beside[2].rgb) || !same(here, beside[3].rgb))
        weave = woven(p, self, beside);
    result.rgb = here - weave.xyz;
    if (weave.w < 1.0) {
        vec3 out_ = stands(here, beside[0].rgb, beside[1].rgb);
        vec3 filtered = here;
        if (dot(out_, out_) >= 0.00000001)
            filtered = trapped(p, here, out_, result.a);
        result.rgb = mix(filtered, result.rgb, weave.w);
    }
    result.a = max(result.a, weave.w);
    return result;
}

#elif defined(VIDEO)
extern highp Image lines;        /* the lines' light, some samples to a dot */
extern highp Image dots;         /* three of them to each dot (WEAVE), */
extern highp Image ran;         /* and what the trap and the dithers made of them (DOTS) */

/* For a scene with edges between dots: what DOTS did to its dots, laid on the raster's samples, whose edges stay where they
   are. A sample is of the one or the other of the two it lies between, or a mixture where an edge crosses it, and has as much of
   what was done to each as it has of its colour. */
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 coord)
{
    vec4 result;
    ivec2 p = ivec2(coord);
    result = texelFetch(lines, p, 0);
    vec3 here = result.rgb;
    int last = textureSize(dots, 0).x - 1;
    float at = (float(p.x) + 0.5) * float(last + 1) / love_ScreenSize.x - 0.5;
    ivec2 l = ivec2(clamp(int(floor(at)), 0, last), p.y), r = ivec2(min(l.x + 1, last), p.y);
    vec3 a = texelFetch(dots, l, 0).rgb, b = texelFetch(dots, r, 0).rgb;
    vec4 ra = texelFetch(ran, l, 0), rb = texelFetch(ran, r, 0);
    vec3 done_a = ra.rgb - a, done_b = rb.rgb - b, d = b - a;
    float apart = dot(d, d), t = apart > 0.0000001 ? clamp(dot(here - a, d) / apart, 0.0, 1.0) : at - float(l.x) < 0.5 ? 0.0 : 1.0;
    vec3 done = mix(done_a, done_b, t), off = here - mix(a, b, t);
    float much = dot(done, done);
    if (much > 0.0) {
        float match_ = 1.0 - smoothstep(0.1, 0.5, dot(off, off) / much);
        result.rgb = max(here + done * match_, 0.0);
        result.a *= 1.0 - match_ * mix(ra.a, rb.a, t);
    }
    return result;
}

#endif
