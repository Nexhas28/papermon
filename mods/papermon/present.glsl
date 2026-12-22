// The host canvas already contains premultiplied field overlays. Composite
// while upscaling so cached frames need just one native-resolution draw.
extern Image overlay;
vec4 effect(vec4 tint, Image field, vec2 uv, vec2 screen) {
    vec4 top=Texel(overlay,uv);
    return top+(1.-top.a)*Texel(field,uv);
}
