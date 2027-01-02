// Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
// Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
// LÖVE declares effect with mediump floats on ES. Match that declaration
// before switching precision. Read the original fragment coordinates so
// adjacent texels remain distinct even on wide, high-DPI displays.
highp vec4 cathodePass(Image tex, highp vec2 coord);
vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 pixel)
{
    return cathodePass(tex, love_PixelCoord);
}
