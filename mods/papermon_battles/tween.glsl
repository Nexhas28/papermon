// Poses in between two poses of a sprite. SEEK finds how far each part of one
// pose moves on its way to the other, TRUST rates what was found, MEND lets
// doubtful parts follow their neighbours, and MOVE draws a pose on its way.
#ifdef VERTEX
#ifdef MOVE
extern highp sampler2D flow;
extern sampler2D here;
extern highp float size;
extern highp float part;
vec4 position(mat4 tp,vec4 vertex) {
    // Every pixel is a square of its own. Shared corners leave no gaps.
    vertex.xy+=Texel(flow,vertex.xy/size).xy*part;
    if (Texel(here,VertexTexCoord.xy).a<.5) vertex.xy=vec2(-9.);
    return tp*vertex;
}
#else
vec4 position(mat4 tp,vec4 vertex) { return tp*vertex; }
#endif
#endif
#ifdef PIXEL
#ifdef MOVE
vec4 effect(vec4 color,Image pose,vec2 uv,vec2 screen) { return Texel(pose,uv); }
#else
extern highp float size;
#ifdef MEND
extern highp float stride;
vec4 effect(vec4 color,Image flow,vec2 uv,vec2 screen) {
    highp vec4 own=Texel(flow,uv);
    highp vec3 sum=vec3(0.);
    float all=0.;
    for (int j=-2;j<=2;j++) for (int i=-2;i<=2;i++) {
        vec2 o=vec2(float(i),float(j));
        float k=exp(-.35*dot(o,o));
        highp vec4 q=Texel(flow,uv+o*stride/size);
        sum+=vec3(q.xy,1.)*q.w*k;
        all+=k;
    }
    if (sum.z<1e-5) return own;
    return vec4(mix(sum.xy/sum.z,own.xy,smoothstep(0.,.25,own.w)),0.,max(own.w,min(1.,1.5*sum.z/all)*.5));
}
#else
extern Image here;
extern Image there;
const vec4 weight=vec4(1.,1.,1.,2.);
#ifdef TRUST
extern Image back;
vec4 effect(vec4 color,Image flow,vec2 uv,vec2 screen) {
    highp vec2 f=Texel(flow,uv).xy;
    if (Texel(here,uv).a<.5) return vec4(0.);
    float cost=0.,all=.001;
    for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) {
        highp vec2 q=uv+vec2(float(i),float(j))/size;
        vec4 a=Texel(here,q);
        cost+=a.a*dot(abs(a-Texel(there,q+f/size)),weight);
        all+=a.a;
    }
    cost/=all;
    // The way back should end where it began.
    highp vec2 miss=f+Texel(back,uv+f/size).xy;
    float home=Texel(there,uv+f/size).a;
    return vec4(f,0.,exp(-cost*cost*4.)*mix(.1,1.,exp(-dot(miss,miss)*.12)*home));
}
#else
// Pixels of the last pass for one of this pass.
extern highp float gain;
#ifndef REACH
#define REACH 1
#endif
extern highp float stride;
extern float still;
extern float together;
vec4 effect(vec4 color,Image flow,vec2 uv,vec2 screen) {
    if (Texel(here,uv).a<.02) return vec4(Texel(flow,uv).xy*gain,0.,0.);
    vec4 a[25];
    float all=.001;
    highp vec3 mean=vec3(0.);
    int n=0;
    for (int j=-2;j<=2;j++) for (int i=-2;i<=2;i++) {
        highp vec2 q=uv+vec2(float(i),float(j))/size;
        vec4 c=Texel(here,q);
        a[n]=c;
        all+=c.a;
        mean+=vec3(Texel(flow,q).xy*gain,1.)*c.a;
        n++;
    }
    mean.xy/=max(mean.z,.001);
    highp vec2 own=Texel(flow,uv).xy*gain,best=own;
    float least=1e9;
    for (int v=-REACH;v<=REACH;v++) for (int u=-REACH;u<=REACH;u++) {
        highp vec2 o=vec2(float(u),float(v))*stride;
#ifdef SPREAD
        highp vec2 f=Texel(flow,uv+o/size).xy*gain;
#else
        highp vec2 f=own+o;
#endif
        float cost=0.;
        n=0;
        for (int j=-2;j<=2;j++) for (int i=-2;i<=2;i++) {
            vec4 c=a[n];
            if (c.a>0.) cost+=c.a*dot(abs(c-Texel(there,uv+(vec2(float(i),float(j))+f)/size)),weight);
            n++;
        }
        cost=cost/all+still*length(f)+together*length(f-mean.xy);
        if (u==0 && v==0) cost-=.0005;
        if (cost<least) { least=cost;best=f; }
    }
    return vec4(best,0.,1.);
}
#endif
#endif
#endif
#endif
