// Bound the casters in small blocks of the sun map. Most raised surfaces are
// lit across the whole shadow filter, and their own slope explains every
// height in it. Four lookups here can then replace sixteen in light.glsl.
// Each texel holds a plane, its middle and rise per step, and the most that
// any height in the block stands above it.
extern highp float texel;
#ifdef WIDE
// Exactly four taps of the coarse filter, which reads every third texel.
vec4 effect(vec4 colour,Image heights,vec2 uv,vec2 screen) {
    highp float step=3.*texel;
    highp vec4 h=vec4(Texel(heights,uv).r,Texel(heights,uv+vec2(step,0.)).r,
        Texel(heights,uv+vec2(0.,step)).r,Texel(heights,uv+step).r);
    // Two rises through four points leave the same error on each diagonal.
    highp float ad=h.x+h.w,bc=h.y+h.z;
    return 10.*vec4(.25*(ad+bc),.5*(h.y+h.w-h.x-h.z),.5*(h.z+h.w-h.x-h.y),.25*abs(ad-bc));
}
#else
// A least squares plane through 3x3 texels for the fine filter.
vec4 effect(vec4 colour,Image heights,vec2 uv,vec2 screen) {
    highp vec3 a=vec3(Texel(heights,uv+vec2(-texel,-texel)).r,Texel(heights,uv+vec2(0.,-texel)).r,Texel(heights,uv+vec2(texel,-texel)).r);
    highp vec3 b=vec3(Texel(heights,uv+vec2(-texel,0.)).r,Texel(heights,uv).r,Texel(heights,uv+vec2(texel,0.)).r);
    highp vec3 c=vec3(Texel(heights,uv+vec2(-texel,texel)).r,Texel(heights,uv+vec2(0.,texel)).r,Texel(heights,uv+vec2(texel,texel)).r);
    highp vec3 rows=vec3(a.x+a.y+a.z,b.x+b.y+b.z,c.x+c.y+c.z);
    highp float sum=rows.x+rows.y+rows.z;
    if (sum==0.) return vec4(0.);
    highp float middle=sum/9.;
    highp vec2 rise=vec2(a.z+b.z+c.z-a.x-b.x-c.x,rows.z-rows.x)/6.;
    highp vec3 line=middle+vec3(-rise.x,0.,rise.x);
    a-=line-rise.y;
    b-=line;
    c-=line+rise.y;
    highp vec3 most=max(a,max(b,c));
    return 10.*vec4(middle,rise,max(most.x,max(most.y,most.z)));
}
#endif
