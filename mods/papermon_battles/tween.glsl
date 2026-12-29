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
    if (Texel(here,VertexTexCoord.xy).a<.5) {
        vertex.xy=vec2(-9.);
    } else {
        vertex.xy+=Texel(flow,vertex.xy/size).xy*part;
    }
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
    if (own.w>=.5) return own;
    highp float step=stride/size;
    highp vec3 sum=vec3(own.xy,1.)*own.w;
    const float w1=.70468809;
    const float w2=.24659696;
    const float invAll=1.5/8.42491323;
    for (int j=-2;j<=2;j++) {
        float wj=j==0 ? 1. : (j==-1 || j==1 ? w1 : w2);
        for (int i=-2;i<=2;i++) {
            if (i==0 && j==0) continue;
            float wi=i==0 ? 1. : (i==-1 || i==1 ? w1 : w2);
            float k=wi*wj;
            highp vec4 q=Texel(flow,uv+vec2(float(i),float(j))*step);
            sum+=vec3(q.xy,1.)*q.w*k;
        }
    }
    if (sum.z<1e-5) return own;
    return vec4(mix(sum.xy/sum.z,own.xy,smoothstep(0.,.25,own.w)),0.,max(own.w,min(1.,sum.z*invAll)*.5));
}
#else
extern Image here;
extern Image there;
const vec4 weight=vec4(1.,1.,1.,2.);
#ifdef TRUST
extern Image back;
vec4 effect(vec4 color,Image flow,vec2 uv,vec2 screen) {
    vec4 center=Texel(here,uv);
    if (center.a<.5) return vec4(0.);
    highp float invSize=1./size;
    highp vec2 f=Texel(flow,uv).xy;
    highp vec2 fUV=f*invSize;
    highp vec2 dst=uv+fUV;
    vec4 thereCenter=Texel(there,dst);
    float cost=center.a*dot(abs(center-thereCenter),weight),all=.001+center.a;
    for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) {
        if (i==0 && j==0) continue;
        highp vec2 off=vec2(float(i),float(j))*invSize;
        vec4 a=Texel(here,uv+off);
        if (a.a>0.) {
            cost+=a.a*dot(abs(a-Texel(there,dst+off)),weight);
            all+=a.a;
        }
    }
    cost/=all;
    // The way back should end where it began.
    highp vec2 miss=f+Texel(back,dst).xy;
    return vec4(f,0.,exp(-cost*cost*4.)*mix(.1,1.,exp(-dot(miss,miss)*.12)*thereCenter.a));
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
    vec4 center=Texel(here,uv);
    highp vec2 ownRaw=Texel(flow,uv).xy;
    highp vec2 own=ownRaw*gain;
    if (center.a<.02) return vec4(own,0.,0.);
    highp float invSize=1./size;
    vec4 a[25];
    float all=.001;
    highp vec3 mean=vec3(0.);
    int n=0;
    for (int j=-2;j<=2;j++) for (int i=-2;i<=2;i++) {
        vec4 c;
        if (i==0 && j==0) {
            c=center;
            if (together>0.) mean+=vec3(ownRaw,1.)*c.a;
        } else {
            highp vec2 q=uv+vec2(float(i),float(j))*invSize;
            c=Texel(here,q);
            if (together>0. && c.a>0.) mean+=vec3(Texel(flow,q).xy,1.)*c.a;
        }
        a[n]=c;
        all+=c.a;
        n++;
    }
    if (together>0.) mean.xy*=gain/max(mean.z,.001);
    highp vec2 best=own;
    float least=1e9;
    float base0=still*length(own)+(together>0. ? together*length(own-mean.xy) : 0.)-.0005;
    if (base0<least) {
        highp vec2 ownUV=uv+own*invSize;
        float cost=0.;
        n=0;
        for (int j=-2;j<=2;j++) for (int i=-2;i<=2;i++) {
            vec4 c=a[n];
            if (c.a>0.) cost+=c.a*dot(abs(c-Texel(there,ownUV+vec2(float(i),float(j))*invSize)),weight);
            n++;
        }
        least=cost/all+base0;
    }
#ifdef SPREAD
    highp vec2 prev=own;
#endif
    for (int v=-REACH;v<=REACH;v++) for (int u=-REACH;u<=REACH;u++) {
        if (u==0 && v==0) continue;
        highp vec2 o=vec2(float(u),float(v))*stride;
#ifdef SPREAD
        highp vec2 f=Texel(flow,uv+o*invSize).xy*gain;
        if ((f.x==own.x && f.y==own.y) || (f.x==best.x && f.y==best.y) || (f.x==prev.x && f.y==prev.y)) continue;
        prev=f;
#else
        highp vec2 f=own+o;
#endif
        float base=still*length(f)+(together>0. ? together*length(f-mean.xy) : 0.);
        if (base>=least) continue;
        float limit=(least-base)*all;
        highp vec2 baseUV=uv+f*invSize;
        float cost=0.;
        n=0;
        bool abort=false;
        for (int j=-2;j<=2 && !abort;j++) for (int i=-2;i<=2;i++) {
            vec4 c=a[n];
            if (c.a>0.) {
                cost+=c.a*dot(abs(c-Texel(there,baseUV+vec2(float(i),float(j))*invSize)),weight);
                if (cost>=limit) { abort=true; break; }
            }
            n++;
        }
        if (!abort) {
            cost=cost/all+base;
            if (cost<least) { least=cost;best=f; }
        }
    }
    return vec4(best,0.,1.);
}
#endif
#endif
#endif
#endif
