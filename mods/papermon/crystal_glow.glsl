// Lift the lit windows out of Crystal's finished night field, then lay their
// blurred light back over it. light.glsl gives them one colour that no night
// sprite comes near. Test whole pixels before averaging, or a window mixed
// with its frame would match people's faces instead.
extern vec3 windowLight;
extern vec3 spill; // zero to lift, or the most light to lay back
extern highp vec2 viewSize;
vec4 effect(vec4 col,Image image,vec2 q,vec2 pos) {
    if (spill.r>0.) return vec4(spill*(1.-exp(-11.*Texel(image,q).r)),1.);
    highp vec2 inv=1./viewSize;
    highp vec2 start=(floor(q*viewSize)-1.5)*inv;
    float lit=0.;
    for (int y=0;y<4;y++) {
        highp float vy=start.y+float(y)*inv.y;
        for (int x=0;x<4;x++) {
            vec3 d=Texel(image,vec2(start.x+float(x)*inv.x,vy)).rgb-windowLight;
            float d2=dot(d,d);
            if (d2<.0121) lit+=1.-smoothstep(.05,.11,sqrt(d2));
        }
    }
    return vec4(windowLight*lit*.0625,1.);
}
