// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
// LÖVE selects the multiple-output interface from the entry point.
// Only the two SDR captures use the draw texture, never an intermediate.
highp vec4 cathodePass(Image tex, highp vec2 coord);
extern Image unused;
void effect()
{
    highp vec4 v = cathodePass(unused, love_PixelCoord);
    highp uint rg = packHalf2x16(v.rg), ba = packHalf2x16(v.ba);
    highp uvec4 bits = uvec4(rg, rg >> 16u, ba, ba >> 16u);
    love_Canvases[0] = vec4((bits >> 8u) & 255u) / 255.0;
    love_Canvases[1] = vec4(bits & 255u) / 255.0;
}
