extern vec2 stepSize;
vec4 effect(vec4 col,Image image,vec2 q,vec2 pos) {
    vec3 rgb=.227027*Texel(image,q).rgb;
    vec2 d=stepSize*1.384615;
    rgb+=.316216*(Texel(image,q+d).rgb+Texel(image,q-d).rgb);
    d=stepSize*3.230769;
    rgb+=.070270*(Texel(image,q+d).rgb+Texel(image,q-d).rgb);
    return vec4(rgb,1.);
}
