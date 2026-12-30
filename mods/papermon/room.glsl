// Papermon camera in cell units. Keep clip W for perspective-correct
// interpolation on long tabletops and test depth in the same frame.
varying highp vec3 paint;
varying highp vec2 art;
#ifdef VERTEX
attribute vec4 Surface;
attribute vec3 Pigment;
extern highp vec4 camera;
extern highp vec2 centre;
extern highp vec2 focus;
extern highp float depthScale;
vec4 position(mat4 tp,vec4 vertex) {
    vec3 p=vertex.xyz-vec3(focus.x,0.,focus.y);
    float d=p.z*camera.y+p.y*camera.x;
    float k=1.-d*camera.w;
    vec2 offset=vec2(p.x,p.z*camera.x-p.y*camera.y)*camera.z;
    vec4 clip=tp*vec4(centre*k+offset,0.,k);
    clip.z=-d*depthScale;
    art=VertexTexCoord.xy;
    paint=Pigment*(1.-.18*abs(Surface.x)-.07*max(0.,-Surface.z));
    return clip;
}
#endif
#ifdef PIXEL
vec4 effect(vec4 colour, Image sheet,vec2 uv,vec2 screen) {
    return Texel(sheet,art)*vec4(paint,1.);
}
#endif
