// Depth of field and grading for the battle scenes. Alpha holds how far each
// pixel is out of focus. GATHER spreads it at half size, then the last pass
// mixes the result over the sharp picture and grades both together.
#ifdef PIXEL
#ifdef GATHER
extern highp vec2 stride;
#if __VERSION__ >= 120
const highp vec3 disk[22]=vec3[22](
    vec3(-.157208,.144015,.213201),vec3(.026360,-.300357,.301511),
    vec3(.224681,.293058,.369274),vec3(-.419884,-.074273,.426401),
    vec3(.402247,-.255874,.476731),vec3(-.135577,.504329,.522233),
    vec3(-.259984,-.500592,.564076),vec3(.566433,.206866,.603023),
    vec3(-.591219,.244040,.639602),vec3(.285765,-.610647,.674200),
    vec3(.211620,.674703,.707107),vec3(-.639001,-.370324,.738549),
    vec3(.750785,-.165048,.768706),vec3(-.458808,.652588,.797724),
    vec3(-.106103,-.818885,.825723),vec3(.652093,.549602,.852803),
    vec3(-.878308,.036306,.879049),vec3(.641179,-.638036,.904534),
    vec3(-.042944,.928339,.929320),vec3(-.610886,-.732074,.953463),
    vec3(.968293,.130303,.977008),vec3(-.820882,.571122,1.000000));
#endif
vec4 effect(vec4 color,Image view,vec2 uv,vec2 screen) {
    vec4 centre=Texel(view,uv);
    vec4 sum=vec4(centre.rgb,1.)*(.35+centre.a);
    float spread=centre.a*1.;
#if __VERSION__ < 120
    // GLSL ES 1.00 has no array constructors. Rotate each tap instead.
    highp vec2 turn=vec2(1.,0.);
#endif
    for (int i=0;i<22;i++) {
#if __VERSION__ >= 120
        highp vec3 tapAt=disk[i];
#else
        turn=vec2(turn.x*-.73737-turn.y*.67549,turn.x*.67549+turn.y*-.73737);
        highp float r=sqrt(float(i+1)/22.);
        highp vec3 tapAt=vec3(turn*r,r);
#endif
        vec4 tap=Texel(view,uv+tapAt.xy*stride);
        // Only light which is itself out of focus may reach this far.
        float u=clamp((tap.a-tapAt.z+.35)*2.,0.,1.);
        float w=u*u*(3.-2.*u)+.002;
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
vec4 effect(vec4 color,Image view,vec2 uv,vec2 screen) {
    vec4 sharp=Texel(view,uv);
    vec4 blurred=Texel(soft,uv);
    vec3 c=mix(sharp.rgb,blurred.rgb,smoothstep(.06,.42,max(sharp.a,blurred.a*.9)));
    // A soft bloom from the brightest out-of-focus light.
    c+=max(blurred.rgb-.72,0.)*.22;
    c*=warmth;
    float grey=dot(c,vec3(.30,.59,.11));
    c=mix(vec3(grey),c,1.02);
    vec3 s=clamp(c,0.,1.);
    c=mix(c,s*s*(3.-2.*s),.42);
    vec2 q=(uv-.5)*vec2(1.05,1.);
    c*=1.-vignette*smoothstep(.16,.62,dot(q,q)*1.6);
    c*=1.-shade;
    return vec4(c,1.);
}
#endif
#endif
