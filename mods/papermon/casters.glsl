// Resolve moving silhouettes at mask resolution, not once per screen pixel.
// Keep height separate so raised surfaces can reject shadows below them.
extern Image heights;
extern Image softMask;
extern Image closeMask;
extern highp vec3 window;
extern float radius;
vec4 effect(vec4 colour, Image moving, vec2 uv, vec2 screen) {
    vec2 d=vec2(radius);
    vec2 a=Texel(moving,uv+d).rg+Texel(moving,uv-d).rg;
    vec2 b=Texel(moving,uv+vec2(d.x,-d.y)).rg+Texel(moving,uv-vec2(d.x,-d.y)).rg;
    vec2 actor=.25*(a+b);
    highp vec2 at=uv*window.z+window.xy;
    vec2 wide=Texel(softMask,at).rg;
    float ground=(wide.r>=.004 && wide.g>=wide.r)
        ? wide.r
        : mix(Texel(closeMask,at).r,wide.r,wide.g/max(wide.r,.004));
    return vec4(max(ground,actor.g),max(Texel(heights,at).r,actor.r),0.,1.);
}
