// Integrate each 3x3 block of the sun map for the floor at y=0.
// Compare before filtering so a thin caster only covers its own texels.
extern highp float texel;
extern vec2 sunSlope;
extern float diffusion;
extern highp float datum;

vec4 effect(vec4 colour, Image heights, vec2 uv, vec2 screen) {
    float incidence=inversesqrt(1.+dot(sunSlope,sunSlope));
    float bias=.008+.064*(1.-incidence);
    float threshold=bias+.024;
    vec2 mask=vec2(0.);
    for (int j=-1;j<=1;j++) {
        for (int i=-1;i<=1;i++) {
            highp vec2 at=uv+vec2(float(i),float(j))*texel;
            float h=Texel(heights,at).r*10.+datum;
            if (h>threshold) {
                float covered=smoothstep(.024,.095,h-bias);
                // Attenuate distant blockers before filtering. Keep both
                // channels weighted equally so the penumbra survives at edges.
                float softness=smoothstep(.10,2.4,h);
                mask+=covered*(1.-diffusion*softness)*vec2(1.,softness);
            }
        }
    }
    return vec4(mask/9.,0.,1.);
}
