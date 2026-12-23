// Depth of field and grading for the battle scenes. Alpha holds how far each
// pixel is out of focus. GATHER spreads it at half size, then the last pass
// mixes the result over the sharp picture and grades both together.
#ifdef PIXEL
#ifdef GATHER
extern highp vec2 stride;
vec4 effect(vec4 color,Image view,vec2 uv,vec2 screen) {
    vec4 centre=Texel(view,uv);
    vec4 sum=vec4(centre.rgb,1.)*(.35+centre.a);
    float spread=centre.a*1.;
    highp vec2 turn=vec2(1.,0.);
    for (int i=1;i<=22;i++) {
        turn=vec2(turn.x*-.73737-turn.y*.67549,turn.x*.67549+turn.y*-.73737);
        float r=sqrt(float(i)/22.);
        vec4 tap=Texel(view,uv+turn*r*stride);
        // Only light which is itself out of focus may reach this far.
        float w=smoothstep(r-.35,r+.15,tap.a)+.002;
        float glint=dot(tap.rgb,vec3(.3,.5,.2));
        w*=1.+1.6*smoothstep(.72,1.,glint);
        sum+=vec4(tap.rgb,1.)*w;
        spread+=tap.a;
    }
    return vec4(sum.rgb/sum.a,spread/23.);
}
#else
extern Image soft;
extern vec3 warmth;
extern vec3 shade;
extern float vignette;
extern vec4 frame;
vec4 effect(vec4 color,Image view,vec2 uv,vec2 screen) {
    vec4 sharp=Texel(view,uv);
    vec4 blurred=Texel(soft,uv);
    vec3 c=mix(sharp.rgb,blurred.rgb,smoothstep(.06,.42,max(sharp.a,blurred.a*.9)));
    // A soft bloom from the brightest out-of-focus light.
    c+=max(blurred.rgb-.72,0.)*.22;
    c*=warmth;
    float grey=dot(c,vec3(.30,.59,.11));
    c=mix(vec3(grey),c,1.02);
    c=mix(c,c*c*(3.-2.*c),.42);
    vec2 q=(uv-.5)*vec2(1.05,1.);
    c*=1.-vignette*smoothstep(.16,.62,dot(q,q)*1.6);
    c*=1.-shade;
    return vec4(c,1.);
}
#endif
#endif
