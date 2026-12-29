// Place the battle's layers in its scene. SCENE recolours the backdrop,
// SPRITE draws a crisp layer with no wash/ink, SHADOW draws a flat ground
// shadow, and the default variant handles warps, washes and shadows.
// A position in the game's own 240x160 picture. It runs on past its edges.
varying highp vec2 spot;
#if defined(SPRITE) || defined(SHADOW)
varying highp vec2 layerAt;
#endif
#ifdef VERTEX
extern highp vec4 span;
#if defined(SPRITE)
extern highp vec4 sheet;
extern highp float grain;
#elif defined(SHADOW)
extern highp vec4 sheet;
#elif !defined(SCENE)
extern highp vec3 ownEnd;
extern highp vec3 foeEnd;
#endif
vec4 position(mat4 tp,vec4 vertex) {
#if defined(SPRITE)
    spot=span.xy+vertex.xy*span.zw;
    layerAt=(spot+sheet.zw)*grain;
#elif defined(SHADOW)
    spot=span.xy+vertex.xy*span.zw;
    layerAt=(spot+sheet.zw)/sheet.xy;
#elif !defined(SCENE)
    if (span.z>0.) {
        spot=span.xy+vertex.xy*span.zw;
    } else {
        spot=VertexTexCoord.xy;
        vertex.xy=mix(ownEnd.xy+spot*ownEnd.z,foeEnd.xy+spot*foeEnd.z,vertex.x);
    }
#endif
    return tp*vertex;
}
#endif
#ifdef PIXEL
#ifdef SCENE
// Where the move's palette effect sends black, red, green and blue.
extern Image swatch;
extern highp vec2 shake;
vec4 effect(vec4 color,Image view,vec2 uv,vec2 screen) {
    // Mirror the strip that an earthquake uncovers at the edge.
    vec3 c=Texel(view,1.-abs(1.-abs(uv+shake))).rgb;
    vec3 o=Texel(swatch,vec2(.125,.5)).rgb;
    vec3 r=Texel(swatch,vec2(.375,.5)).rgb-o;
    vec3 g=Texel(swatch,vec2(.625,.5)).rgb-o;
    vec3 b=Texel(swatch,vec2(.875,.5)).rgb-o;
    return vec4(clamp(o+c.r*r+c.g*g+c.b*b,0.,1.),1.);
}
#elif defined(SPRITE)
extern highp vec2 invSheet;
extern float wide;
extern float rim;
extern float ground;
vec4 effect(vec4 color,Image layer,vec2 uv,vec2 screen) {
    if (spot.y>=ground) return vec4(0.);
    highp vec2 cell=floor(layerAt);
    vec2 f=layerAt-cell-.5;
    highp vec2 q=(cell+.5+(f-clamp(f,-rim,rim))*wide)*invSheet;
    if (q.x>0. && q.x<1. && q.y>0. && q.y<1.) return Texel(layer,q)*color;
    return vec4(0.);
}
#elif defined(SHADOW)
extern vec4 ink;
extern float ground;
vec4 effect(vec4 color,Image layer,vec2 uv,vec2 screen) {
    if (spot.y>=ground || layerAt.x<=0. || layerAt.x>=1. || layerAt.y<=0. || layerAt.y>=1.) return vec4(0.);
    return vec4(ink.rgb,1.)*ink.a*Texel(layer,layerAt).a;
}
#else
// The layer's size and the margin it keeps around the picture.
extern highp vec4 sheet;
extern float zoom;
// Pixels of the layer for each pixel of the game's picture.
extern highp float grain;
// The colour and strength of a shadow, or none.
extern vec4 ink;
// The rows which a flash of the whole screen covers, or none.
extern float flood;
// Nothing is drawn below this row.
extern float ground;
vec4 corner(Image layer,float x,float y) { return Texel(layer,(vec2(x,y)+sheet.zw)/sheet.xy); }
vec4 effect(vec4 color,Image layer,vec2 uv,vec2 screen) {
    if (flood<=0. && spot.y>=ground) return vec4(0.);
    highp vec2 at=(spot+sheet.zw)*grain;
    float wide=max(zoom/grain,1.);
    highp vec2 cell=floor(at);
    vec2 f=at-cell-.5;
    float rim=.5-.5/wide;
    highp vec2 q=(cell+.5+(f-clamp(f,-rim,rim))*wide)/(sheet.xy*grain);
    vec4 c=vec4(0.);
    if (q.x>0. && q.x<1. && q.y>0. && q.y<1. && spot.y<ground) c=Texel(layer,q);
    if (ink.a>0.) return vec4(ink.rgb,1.)*ink.a*c.a;
    if (flood>0.) {
        float rows=flood;
        vec2 e=abs(spot-vec2(120.,rows*.5))-vec2(119.5,rows*.5-.5);
        if (max(e.x,e.y)>0.) {
            // A wash needs all four corners. Most frames have a clear first one.
            vec4 wash=corner(layer,.5,.5);
            if (wash.a<=.001) return c*color;
            wash=min(min(wash,corner(layer,239.5,.5)),min(corner(layer,.5,111.5),corner(layer,239.5,111.5)));
            if (wash.a>.001) {
                if (rows<160. && min(corner(layer,.5,159.5).a,corner(layer,239.5,159.5).a)>=wash.a-.01) {
                    rows=160.;
                    e=abs(spot-vec2(120.,rows*.5))-vec2(119.5,rows*.5-.5);
                }
                if (max(e.x,e.y)>0.) c=max(e.x,e.y)<1. ? wash : c+wash*(1.-c.a);
            }
        }
    }
    return c*color;
}
#endif
#endif
