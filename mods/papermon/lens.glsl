extern vec2 pixel;
extern vec2 gameSize;
extern float flashRadius;
extern float strength;
extern float lensScale;
extern float dusk;
extern vec3 timeShade;
// Extra shaft dimming independent of night bloom (unset: follow timeShade).
extern float shaftDim;
extern float outdoors;
extern Image haze;
extern Image atmosphere;
extern highp vec2 volumeSize;
extern float mist;
extern highp Image geometry;
extern Image revealed;
extern highp float inverseDistance;
#ifdef SURVEY
extern highp float depthScale;
#else
const highp float depthScale=.018;
#endif
extern bool hasDepth;
extern vec4 subject;
extern vec4 cutout;
extern highp vec3 probeFeet;
extern highp vec3 probeMiddle;
extern highp vec3 probeHead;
extern highp vec3 probeCrown;

// Invert the depth projection used by light.glsl after the homogeneous
// divide. A surface behind the subject is out of focus even on its row.
highp float distanceAt(highp vec2 uv) {
    highp float z=2.*Texel(geometry,uv).r-1.;
    if (z>.9999) return -28.;
    return z/(z*inverseDistance-depthScale);
}
float obstacle(highp vec3 samplePoint) {
    return smoothstep(.12,.48,distanceAt(samplePoint.xy)-samplePoint.z);
}

// Gather only illumination from the current depth layer. An object
// in the foreground must not darken an unrelated surface behind it.
vec2 lightingAt(highp vec2 uv,highp float depth,float defocus) {
    if(mist<.5 || depth< -23.) return vec2(0.);
    // Read texel centres so the depth test precedes any interpolation
    // between an actor and the floor. The weights sum to four.
    highp vec2 cell=uv*volumeSize;
    highp vec2 start=floor(cell-.5)-.5;
    highp vec2 invVolume=1./volumeSize;
    // Indoors the volume is mostly empty. Four filtered reads average the
    // same sixteen texels, and neither channel is ever negative.
    if (outdoors<.5) {
        highp vec4 mid=(start.xyxy+vec4(.5,.5,2.5,2.5))*invVolume.xyxy;
        vec2 near=Texel(atmosphere,mid.xy).rg+Texel(atmosphere,mid.zy).rg
                 +Texel(atmosphere,mid.xw).rg+Texel(atmosphere,mid.zw).rg;
        if (near.x+near.y==0.) return vec2(0.);
    }
    // The tent is separable, the depth test isn't. Compute eight axis
    // weights once but still test each of the sixteen original depths.
    highp vec4 x=start.x+vec4(0.,1.,2.,3.);
    vec4 wx=max(vec4(0.),1.-.5*abs(x-cell.x));
    highp vec4 u=x*invVolume.x;
    highp float targetDepth=depth*.03125+.5;
    vec3 total=vec3(0.);
    float hazeLight=0.;
    for (int j=0;j<4;j++) {
        highp float y=start.y+float(j);
        highp float v=y*invVolume.y;
        vec3 a=Texel(atmosphere,vec2(u.x,v)).rgb;
        vec3 b=Texel(atmosphere,vec2(u.y,v)).rgb;
        vec3 c=Texel(atmosphere,vec2(u.z,v)).rgb;
        vec3 d=Texel(atmosphere,vec2(u.w,v)).rgb;
        vec4 light=vec4(a.r,b.r,c.r,d.r);
        vec4 distance=abs(vec4(a.b,b.b,c.b,d.b)-targetDepth);
        vec4 w=wx*max(0.,1.-.5*abs(y-cell.y));
        vec4 visible=w*(1.-smoothstep(.079*.03125,.306*.03125,distance));
        total+=vec3(dot(light,visible),dot(vec4(a.g,b.g,c.g,d.g),visible),dot(vec4(1.),visible));
        hazeLight+=dot(light,w);
    }
    // A blurred silhouette needs the surrounding haze too. Fall back
    // to the same four phases where none resolve a thin foreground edge.
    float air=mix(.25*hazeLight,total.x/max(total.z,.001),min(1.,total.z)*(1.-defocus));
    return vec2(air,total.y/max(total.z,1.));
}

#ifdef RESOLVE_EDGES
// Rasterizing a slanted outline leaves stair steps exactly one screen pixel
// tall. Sprites and tiles are enlarged, so their own corners are taller.
// Blend only the first kind and leave the pixel art and its outlines alone.
float gap(vec3 a,vec3 b) {
    vec3 d=abs(a-b);
    return max(d.r,max(d.g,d.b));
}
// Follow a level run of the outline, averaging two pixels per tap. x is the
// distance to the first pixel past its end, or zero while it carries on.
// y is one if the far surface crosses into this row there.
vec2 runEnd(Image tex,vec2 at,vec2 across,vec3 axis,float base,float d) {
    float near=dot(Texel(tex,at).rgb,axis)-base;
    float far=dot(Texel(tex,at+across).rgb,axis)-base;
    if (near<.25 && far>.75) return vec2(0.);
    return vec2(d+(near>.75 || far<.25 ? -.5 : .5),step(.4,near));
}
// Share of this pixel that belongs to the surface on the other side.
float overlap(Image tex,vec2 uv,vec2 across,vec2 along,vec3 here,vec3 there,vec3 behind,float contrast) {
    vec3 axis=there-here;
    axis/=dot(axis,axis);
    float base=dot(here,axis);
    // Terrain texels already fade over one pixel. Don't soften them twice.
    if (dot(behind,axis)-base<-.25 || dot(Texel(tex,uv+2.*across).rgb,axis)-base>1.25) return 0.;
    vec2 a=vec2(0.),b=vec2(0.);
    float d=1.5;
    const int reach=8;
    for (int i=0;i<reach;i++) {
        if (a.x==0.) a=runEnd(tex,uv+along*d,across,axis,base,d);
        if (b.x==0.) b=runEnd(tex,uv-along*d,across,axis,base,d);
        if (a.x*b.x>0.) break;
        // Only the row that gains coverage at the nearer end blends.
        if (a.x+b.x>0. && a.y+b.y<.5) return 0.;
        d+=2.;
    }
    if (a.x+b.x==0.) return 0.;
    if (a.x==0.) a.x=d;
    if (b.x==0.) b.x=d;
    float side=a.x<b.x || (a.x==b.x && a.y>b.y) ? 1. : -1.;
    vec2 end=side>0. ? a : b;
    if (end.y<.5) return 0.;
    // Past a true step the far surface fills this row and our own surface
    // continues one pixel back. Artwork is still the far colour there.
    vec2 past=uv+along*(side*end.x);
    vec3 back=Texel(tex,past-across).rgb;
    float alike=.35*contrast;
    if (gap(Texel(tex,past).rgb,there)>alike || min(gap(back,here),gap(back,behind))>alike) return 0.;
    float run=a.x+b.x-1.;
    // A level eave can turn into a steep gable at this step.
    if (gap(Texel(tex,past-across+along*(side*min(6.,.5*run))).rgb,there)<alike) run=min(run,3.);
    // Area under a line falling from half a pixel to zero at mid-run.
    float left=.5*run-(end.x-1.);
    return left>=1. ? .5-(end.x-.5)/run : left>0. ? left*left/(2.*run) : 0.;
}
vec3 resolveEdge(Image tex,vec2 uv,vec3 here,float visible) {
    vec2 dx=vec2(pixel.x,0.),dy=vec2(0.,pixel.y);
    vec3 n=Texel(tex,uv-dy).rgb,s=Texel(tex,uv+dy).rgb;
    vec3 w=Texel(tex,uv-dx).rgb,e=Texel(tex,uv+dx).rgb;
    vec4 d=vec4(gap(here,n),gap(here,s),gap(here,w),gap(here,e));
    vec2 most=max(d.xz,d.yw);
    float least=.03/visible;
    if (max(most.x,most.y)<least) return here;
    bool up=d.x>d.y,west=d.z>d.w;
    vec3 v=up ? n : s,h=west ? w : e;
    float a=0.,b=0.;
    if (most.x>=least) a=overlap(tex,uv,up ? -dy : dy,dx,here,v,up ? s : n,most.x);
    if (most.y>=least) b=overlap(tex,uv,west ? -dx : dx,dy,here,h,west ? e : w,most.y);
    return a>b ? mix(here,v,a) : mix(here,h,b);
}
#endif

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 here) {
    // Outside the Flash circle the final field is fully black. Reject
    // those pixels before the depth, blur and sixteen lighting samples.
    float visibility=1.;
    if (flashRadius>=0.) {
        float range=length((uv-.5)*gameSize);
        visibility=1.-smoothstep(max(0.,flashRadius-1.6),flashRadius+.001,range);
        if (visibility==0.) return vec4(0.,0.,0.,1.);
    }
    vec2 delta=uv-vec2(.5,.53);
    highp float rawDepth=hasDepth ? distanceAt(uv) : delta.y*14.+subject.w;
    highp float z=rawDepth-subject.w;
    // The fallback already measures screen distance. Keep lighting and
    // occlusion in world units even when the focus band widens.
    float focusDistance=abs(z)*(hasDepth ? lensScale : 1.);
#ifdef UPRIGHT_FOCUS
    // A tall front rises towards the camera, far out of the focus band.
    // Blur it no more than the ground on the same row of the screen,
    // which is .879 (cot 48.7) further away for each map pixel up.
    if (hasDepth) focusDistance=min(focusDistance,.879*lensScale*abs(uv.y/pixel.y-subject.y)/subject.z);
#endif
    float coc=smoothstep(1.86,6.65,focusDistance)*(.46+.47*outdoors);
    float defocus=min(1.,coc*strength);
    // Finish the depth gather before loading scene colour and haze. The
    // outline search also needs several colours live at once.
    vec2 light=lightingAt(uv,rawDepth,defocus);
    vec3 sharp=Texel(tex,uv).rgb;
#ifdef RESOLVE_EDGES
    // Below two screen pixels per map pixel, art and steps look the same.
    if (subject.z>=32.) sharp=resolveEdge(tex,uv,sharp,1.-defocus);
#endif
    sharp*=1.-light.y*vec3(1.,.945,.84);
    vec3 blur=Texel(haze,uv).rgb;
    vec3 c=mix(sharp,blur,defocus);

    vec2 offset=(uv/pixel-subject.xy)/subject.z;
    float radius=length(offset*vec2(1.09,.94));
    // Keep the entire footprint visible when an object masks the actor.
    // Composite the small alternate view only where the depth probes
    // actually detect a foreground obstruction. Avoid alpha stippling.
    if (cutout.z>0. && radius<1.78) {
        // A low object can cover the toes naturally. Open a sight line
        // only if it also reaches the body, head or top of the hat.
        float cover=1.;
        float density=.74;
        if (hasDepth) {
            float feet=obstacle(probeFeet),mid=obstacle(probeMiddle);
            float head=obstacle(probeHead),top=obstacle(probeCrown);
            cover=max(mid*mix(.87,1.,feet),max(head,top));
            density=smoothstep(.7,3.8,feet+mid+head+top);
        }
        if (cover>.025) {
            vec2 localUV=(uv/pixel-cutout.xy)/cutout.z;
            vec4 layer=Texel(revealed,localUV);
            // A broad roof should show the ground at the trainer's feet.
            // Leave a thin beam translucent across the silhouette to keep
            // the depth ordering obvious while walking underneath it.
            vec2 d=vec2(.048*subject.z/cutout.z,0.);
            float rim=max(max(Texel(revealed,localUV+d).a,Texel(revealed,localUV-d).a),
                          max(Texel(revealed,localUV+d.yx).a,Texel(revealed,localUV-d.yx).a));
            float surround=mix(.43,.85,density)*(1.-smoothstep(.56,1.61,radius));
            float opacity=mix(.78+.17*density,.66,cutout.w);
            float window=max(surround*(1.-.52*cutout.w)+.078*rim,layer.a*opacity);
            c=mix(c,layer.rgb,min(.967,window)*smoothstep(.025,.73,cover));
        }
    }
    // Bright areas bloom in the colour of the light that made them.
    vec3 glowColour=mix(vec3(1.,.945,.703),vec3(1.,.654,.348),dusk);
    float bright=smoothstep(.68,1.,dot(blur,vec3(.28,.61,.11)));
    // After dark only lamps and windows are this bright, so let them flare.
    float night=outdoors*max(0.,dot(timeShade,vec3(.3,.59,.11)));
    c+=blur*glowColour*(bright*(.060+.032*outdoors+1.1*night)*strength);
    float vig=dot(delta*vec2(1.04,.91),delta);
    c*=1.006-(.31+.20*outdoors)*vig;
    c=(c-.41)*1.046+.41;
    c=mix(vec3(dot(c,vec3(.23,.66,.11))),c,.953);
    c+=vec3(.009,.020,.034)*max(0.,1.-c.g*1.9);
    float air=light.x;
    c+=glowColour*air*(.56+.34*dusk)*(1.-c*.77)*(1.-max(night,shaftDim));
    float peak=max(c.r,max(c.g,c.b));
    if (peak>.887) {
        // Approaches .998, so a window at night never clips.
        float over=peak-.887;
        c*=(.887+over/(1.+9.*over))/peak;
    }
    return vec4(c*visibility,1.);
}
