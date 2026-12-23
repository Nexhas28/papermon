extern vec3 stepSize;
vec4 effect(vec4 col,Image image,vec2 q,vec2 pos) {
    vec3 centre=Texel(image,q).rgb;
    float side=stepSize.z;
    if (side>0.) {
        vec3 pair=Texel(image,q+stepSize.xy).rgb+Texel(image,q-stepSize.xy).rgb;
        return vec4((.999999-2.*side)*centre+side*pair,1.);
    }
    vec3 rgb=.227027*centre;
    vec2 d=stepSize.xy*1.384615;
    rgb+=.316216*(Texel(image,q+d).rgb+Texel(image,q-d).rgb);
    d=stepSize.xy*3.230769;
    rgb+=.070270*(Texel(image,q+d).rgb+Texel(image,q-d).rgb);
    return vec4(rgb,1.);
}
