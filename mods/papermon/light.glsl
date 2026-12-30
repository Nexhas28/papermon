// Match shared precision across ES stages without changing LÖVE’s effect signature.
extern highp float originY;
extern highp float streetDepth;
// The lowest rock on the map, at or below zero. Shadows measure from it.
extern highp float datum;
// Orthographic light projection. The field camera can use either lens.
#ifdef COMPACT
extern highp vec4 fieldCentres;
extern highp vec4 fieldPose;
#define centre fieldCentres.xy
#define shadowCentre fieldCentres.zw
#define walkAt fieldPose.xy
#define focus (fieldPose.xy+vec2(0.,.1))
#define moment fieldPose.z
#define eyeLevel fieldPose.w
#else
extern highp vec2 centre;
extern highp float eyeLevel;
extern highp vec2 walkAt;
extern highp vec2 shadowCentre;
extern highp float moment;
#endif
extern highp vec2 worldOffset;
extern highp vec2 resolution;
extern highp vec4 camera; // sin, cos, pixels per cell, inverse distance
#ifdef SURVEY
extern highp float depthScale;
#else
const highp float depthScale=.018;
#endif
// A battle view turned about its centre: sin, 1-cos (unset: not turned).
extern highp vec2 viewTurn;
highp vec2 turned(highp vec2 d) {
    highp float s=viewTurn.x,c=1.-viewTurn.y;
    return vec2(c*d.x-s*d.y,s*d.x+c*d.y);
}
// A battle view tilted low: nothing within this many cells of the lens
// (unset: all of it). A clump of grass there would fill the picture.
extern highp float nearCut;
bool nearLens(highp vec3 p) {
    if (nearCut<=0. || camera.w<=0.) return false;
    highp float depth=turned(p.xz-centre).y*camera.y+(p.y-eyeLevel)*camera.x;
    return depth>1./camera.w-nearCut;
}
extern highp vec2 cropOrigin;
extern highp vec2 sunSlope;
extern highp float extent;
varying highp vec3 worldPos;
varying highp vec2 continuousXZ;
#ifdef COMPACT
varying highp vec3 sunCoord;
varying mediump float sunWeight;
#ifdef VERTEX
extern highp vec2 sheetSize;
extern highp vec4 gridBounds;
extern float backgroundFlash;
extern float indoors;
extern float dusk;
// The time of day outdoors (timeofday.lua): how much of each channel of the
// daylight is gone. 0, as a shader that is never told, keeps the day.
extern vec3 timeShade;
extern float cave;
#endif
varying mediump vec4 surface;
varying mediump vec3 tint;
#else
varying highp vec4 surface;
varying highp vec3 tint;
#endif
varying highp vec2 tileUV;
varying highp vec4 clampArea;
#if !defined(SUN_PASS) && !defined(MIRROR_PASS) && !defined(OPAQUE_PASS)
// Every rate below completes a whole number of cycles in eight seconds.
// Keep the clock small on phones and continuous across the 7200s wrap.
highp float waterTime() { return mod(moment,8.); }
const highp float turn=6.28318530718;
highp float jetPhase(highp vec2 at) {
    return waterTime()*2.25-dot(at+worldOffset,vec2(.317,.433));
}
#endif
#ifdef VERTEX
attribute vec4 Surface;
attribute vec3 Pigment;
attribute vec4 SampleRect;
attribute vec4 Placement;
attribute vec3 Dimensions;
attribute vec2 MaterialUV;
extern bool repeated;
extern bool manual;
extern vec4 modelPosition;
extern vec3 modelScale;
extern vec2 modelMaterial;
extern vec2 tileSize;

vec4 position(mat4 tp,vec4 vertex) {
#if defined(SUN_PASS) || defined(MIRROR_PASS)
    // Floors and water neither cast nor reflect themselves. Clip the whole
    // primitive instead of rasterizing it only to discard every fragment.
    if (Surface.w==5. || Surface.w==2. || Surface.w==19. || Surface.w==20. || Surface.w==25.
            || (Surface.w>=31. && Surface.w<=40.))
        return vec4(2.,2.,2.,1.);
#endif
    surface=Surface;
    bool upright=Surface.w==29.;
    if (upright) surface.w=0.;
    tint=Pigment;
    vec3 p=vertex.xyz;
    bool livePose=(Surface.w==4. || Surface.w==26.) && SampleRect.x<0.;
    if (livePose) surface.x=0.;
#if defined(SUN_PASS) || defined(MIRROR_PASS)
    // Move the visible soles onto the support along the main view ray
    // before reflecting. Transparent padding must not double at the waterline.
    if (livePose) {
        p.y-=SampleRect.w;
        p.z-=SampleRect.w*camera.y/camera.x;
    }
#endif
    vec2 planted=p.xz;
    float aboveRoot=p.y;
    tileUV=VertexTexCoord.xy;
    clampArea=SampleRect;
    if (repeated) {
        vec4 site=manual ? modelPosition : Placement;
        vec3 size=manual ? modelScale : Dimensions;
        vec2 uv0=manual ? modelMaterial : MaterialUV;
        p=p*size+site.xyz;
        planted=site.xz;
        aboveRoot*=size.y;
        surface.xyz=normalize(surface.xyz/size);
        tileUV=(tileUV+uv0)*tileSize;
        clampArea=(clampArea+uv0.xyxy)*tileSize.xyxy;
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
        if (Surface.w==41.) {
            // Two exact 24-bit words in the material slot select standing blades.
            // Every vertex in a blade tests the same bit and shares the same root.
            if (fract(dot(uv0,VertexTexCoord.xy))<.5) return vec4(2.,2.,2.,1.);
            float root=fract(SampleRect.x+site.w*SampleRect.y);
            p.x+=root-SampleRect.x;
#ifdef GL_ES
            // Rotate the single band by whole mask rows, keeping roots
            // at pixel centres and breaking up stripes on adjacent tiles.
            p.z=site.z+fract(vertex.z+floor(site.w*16.)/16.);
#endif
            vec2 field=vec2(site.x+root,p.z)+worldOffset;
            float wave=dot(field,vec2(1.7,.72))+mod(moment,8.)*1.57079633;
            p.x+=SampleRect.z*(sin(wave)+.25*sin(2.*wave+field.y));
            // One pigment per standing fan. Keep the same warm daylight and
            // shadow treatment as the native mint underneath.
            float tone=fract(SampleRect.w+site.w*.618034);
            float light=tone<.125 ? .80 : tone<.20833 ? 1.21 : tone<.25 ? 1.35 : 1.035;
            tint=vec3(light*1.032);
            surface.w=5.;
            tileUV=vec2(1.,0.)+vec2(-5.46875,.53125)*tileSize;
            clampArea=tileUV.xyxy;
        } else
#endif
        tint*=site.w;
    }
    // Ripple quads use a local radial coordinate. The texture atlas
    // can move when the next map patch is built, even at a fixed pose.
    // Normalize before interpolation so the inner and outer edges are
    // exactly zero and one for swimmer ripples.
    if (Surface.w==18.) tileUV.y=step(.5*(clampArea.y+clampArea.w),tileUV.y);
#if !defined(SUN_PASS) && !defined(MIRROR_PASS) && !defined(OPAQUE_PASS) && !defined(NO_SPRAY)
    if (Surface.w==23.) {
        // Flight time and the key-light side of the round jet. Sample
        // the phase in world space so neighbouring jets don't flash in sync.
        tileUV=vec2(Pigment.r,dot(surface.xyz,vec3(-.72,.47,.51)));
        // A small change in pressure travels with the water. Keep the
        // two endpoints pinned to the spout and the impact ring.
        float arc=4.*Pigment.r*(1.-Pigment.r);
        p.y+=.018*arc*sin(turn*fract(.5*jetPhase(p.xz)-Pigment.r));
        tint=vec3(1.);
    } else if (Surface.w==24. || Surface.w==38.) {
        tileUV=(tileUV-clampArea.xy)/(clampArea.zw-clampArea.xy)-.5;
    } else if (Surface.w==31.) {
        clampArea.x=fract(jetPhase(SampleRect.xy));
    } else if (Surface.w==32.) {
        // A bead leaves the pool with the passing crest. Gravity brings
        // it back just as the ripple reaches the edge of the disc.
        float age=fract(jetPhase(SampleRect.xy)-step(0.,Pigment.x)*.14);
        if (SampleRect.z>.5) {
            age=fract(waterTime()*1.75-dot(SampleRect.xy+worldOffset,vec2(2.321,.717)));
        }
        p.xz+=Pigment.xz*age;
        p.y+=Pigment.y*4.*age*(1.-age);
        clampArea.x=age;
        tint=vec3(1.);
    } else if (Surface.w==33.) {
        tileUV.y=step(.5*(clampArea.y+clampArea.w),tileUV.y);
    } else if (Surface.w==39. || Surface.w==40.) {
        // Flight coordinates on the fountain, independent of atlas placement.
        // The rim stays pinned. The bottom of each sheet and its wash
        // share a wave so pressure changes can't open a seam at impact.
        tileUV=(tileUV-clampArea.xy)/(clampArea.zw-clampArea.xy);
        float flight=Surface.w==40. ? 1. : tileUV.y;
        highp float phase=turn*(waterTime()*1.625-flight)+dot(p.xz+worldOffset,vec2(8.7,5.1));
        float strength=Surface.w==40. ? 1.-tileUV.y : flight;
        p.xz+=.047*strength*vec2(sin(phase),cos(phase));
        p.y+=.08*flight*(1.-flight)*sin(phase);
    }
#endif
    if (Surface.w==3.0 || Surface.w==1.0 || Surface.w==11.0 || Surface.w==12.0) {
        vec2 root=p.xz+worldOffset;
        if (Surface.w==3.) {
            // Share the pressure across the fan so a foot passing over
            // one edge can't pull the two sides of a leaf apart.
            vec2 d=planted-walkAt;
            float pressure=1.-smoothstep(.06,.73,length(d));
            // Every blade ends at source row 16. Pin it there, letting
            // the tips lean away and part slightly around the ankle.
            aboveRoot*=smoothstep(0.,.35,1.-VertexTexCoord.y);
            float bend=aboveRoot*pressure;
            p.xz+=(.60*d+.12*vertex.xz)*bend;
            p.y-=.08*bend;
            // Shade from root to tip in model space, even on a terrace.
            tint*=.86+.28*smoothstep(.15,.65,vertex.y);
        }
        float motion=sin(root.x*1.7+root.y*.72+moment*1.6)+.25*sin(root.y*4.0+moment*3.2);
        p.x+=motion * (Surface.w==3.0 ? aboveRoot*.085 : Surface.w>=11.0 ? aboveRoot*.042 : max(0.,aboveRoot-.8)*.010);
    }
    worldPos=p;
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
    // Shade the fan at its roots while retaining real blade depth.
    if (Surface.w==41.) worldPos.y-=aboveRoot;
#endif
    // Translate before interpolation. A long route can have its local
    // origin moved by over 100 cells on the frame of a crossing. Rounding
    // the two results separately can flip an entire row of wave pixels.
    continuousXZ=p.xz+worldOffset;
#ifdef COMPACT
    // Light once per vertex, not once for every covered screen pixel.
    float kind=surface.w;
    bool actor=kind==4. || kind==26.;
    bool floorFace=kind==5. || kind==25.;
    bool water=kind==2. || kind==19. || kind==20. || (kind>=34. && kind<=37.);
    // Closed solid faces use flat normals and can skip rasterization.
    highp vec3 eye=vec3(centre.x,eyeLevel,centre.y)*camera.w+vec3(viewTurn.x*camera.y,camera.x,(1.-viewTurn.y)*camera.y);
    highp float facing=dot(surface.xyz,eye-p*camera.w);
    if (kind==-2. && facing<=0.) return vec4(2.,2.,2.,1.);
    vec3 sky=mix(vec3(.53,.635,.765),vec3(.47,.44,.71),dusk);
    vec3 direct=mix(vec3(.66,.51,.29),vec3(.90,.41,.13),dusk);
    float incidence=max(dot(surface.xyz,normalize(vec3(sunSlope.x,1.,sunSlope.y))),0.);
    sunCoord=vec3(.5+(p.xz-shadowCentre-worldPos.y*sunSlope)/extent,worldPos.y);
    sunWeight=actor || kind==8. || kind==9. ? .15 : .24+.76*incidence;
    vec3 light=sky+direct*incidence;
    if (indoors>.5) {
        light=vec3(.665,.695,.785)+vec3(.385,.325,.205)*incidence;
        if (cave<.5) sunWeight*=.68;
    }
    if (cave>.5) light*=.58+.42*max(0.,1.-length(p.xz-focus)*.16);
    if (floorFace && indoors<.5) light*=vec3(.98,.85,.77);
    if (kind==1.) light*=vec3(.76,.88,.84);
    if (water) light*=1.+.06*sin((p.z+worldOffset.y)*13.+moment*2.);
    if (actor || (kind>=7. && kind<=9.)) light=vec3(1.);
    if (indoors<.5) light*=1.-timeShade;
    tint*=light;
    surface.x=clamp(1.-worldPos.y*4.,0.,1.)*.78;
    if (streetDepth>0. && worldPos.y<-.05) {
        sunWeight=0.;
        surface.x=0.;
    }
    continuousXZ=(p.xz-gridBounds.xy)/gridBounds.zw;
#ifndef DAYLIGHT
    surface.y=actor || kind==8. || kind==9. || kind==16. ? 0. : backgroundFlash;
    tint*=1.-surface.y;
#endif
#ifdef OPAQUE_PASS
    surface.z=kind<0. || kind==11. || kind==12. ? 0. : 1.;
#else
    // Smoothed normals can change direction within a textured triangle.
    // Interpolate facing so a single hidden corner cannot stretch the face.
    surface.z=facing;
    if (kind>=0. && (kind<4. || floorFace || kind==6. || (kind>=10. && kind<15.) || water || kind==21. || kind==27. || kind==28.)) {
        vec2 inset=min(.5*(clampArea.zw-clampArea.xy),.5/sheetSize);
        clampArea+=vec4(inset,-inset);
    } else if (kind!=17. && (kind<30. || kind>32.) && !livePose) clampArea=vec4(-2.,-2.,2.,2.);
#endif
#endif
    vec2 d=turned(p.xz-centre);
#ifdef SUN_PASS
    vec2 xy=((p.xz-shadowCentre-p.y*sunSlope)/extent+.5)*resolution;
    vec4 result=tp*vec4(xy,0.,1.);
    result.z=.85-(p.y-datum)*.16;
    return result;
#else
#ifdef MIRROR_PASS
    // Project the pose relative to its support. The visible sprite
    // already rises by this height above the waterline.
    float mirrorOffset=livePose ? Surface.x : 0.;
    float elevation=mirrorOffset-p.y;
#else
    float elevation=p.y;
#endif
    elevation-=eyeLevel;
    float depth=d.y*camera.y+elevation*camera.x;
    float k=max(.25,1.0-depth*camera.w);
    vec2 projected=vec2(d.x, d.y*camera.x-elevation*camera.y);
    // Scale the whole frame at its feet. Keep upright plane depth for
    // occlusion, with affine sprite UVs even at the edge of the DS lens.
    float clipDepth=-depth*depthScale;
    if (livePose) {
        float foot=SampleRect.z;
#ifdef MIRROR_PASS
        foot=mirrorOffset-foot;
#endif
        float footDepth=d.y*camera.y+(foot-eyeLevel)*camera.x;
        float footK=max(.25,1.-footDepth*camera.w);
#ifdef MIRROR_PASS
        // Sort the reflected billboard at its feet. Otherwise its head
        // recedes behind the underside of the same elevated walkway.
        clipDepth=-footDepth*depthScale;
#else
        clipDepth*=footK/k;
#endif
        k=footK;
    }
    // Keep the painted centreline on the projected stem. Height follows
    // the room's verticals, while leaf depth cannot pull a tip sideways.
    if (upright && camera.w>0.) {
        vec2 root=turned(floor(p.xz)+.5-centre);
        float eyeDistance=camera.y-root.y*camera.w;
        projected.x-=root.x*(d.y-root.y)*camera.w/max(.25,eyeDistance);
    }
#ifdef COMPACT
    // Stay in homogeneous coordinates: no divide and multiply by k.
    vec2 xy=(resolution*vec2(.5,originY)-cropOrigin)*k+projected*camera.z;
    vec4 result=tp*vec4(xy,0.,k);
#else
    vec2 xy=resolution*vec2(.5,originY)+projected*camera.z/k-cropOrigin;
    vec4 result=tp*vec4(xy,0.,1.);
    result.xy*=k;
#endif
    // Clip-space depth must be linear before the perspective divide.
    // Multiplying it by k made large coplanar faces bow through their trim.
    result.z=clipDepth;
    result.w=k;
#ifdef SOLID
    // The back of a closed solid goes behind the far plane, in place of the
    // discard in effect(). Its outline stays put, so a face seen exactly
    // edge on cannot stretch if rounding differs between its corners.
    vec3 toward=vec3(centre.x,eyeLevel,centre.y)*camera.w+vec3(viewTurn.x*camera.y,camera.x,(1.-viewTurn.y)*camera.y);
    if (Surface.w==-2. && dot(surface.xyz,toward-p*camera.w)<=0.) result.z=2.*k;
#endif
    return result;
#endif
}
#endif

#ifdef PIXEL
#if !defined(SUN_PASS) && !defined(MIRROR_PASS) && !defined(OPAQUE_PASS)
// Follow map pixels, with a narrow transition at the boundary. The
// texture stays put when the camera moves or the atlas is repacked.
highp vec2 waterPixel(highp vec2 p) {
    highp vec2 uv=p*16.;
    highp vec2 edge=floor(uv+.5);
    return (edge+clamp((uv-edge)*3.5,-.5,.5))/16.;
}

vec3 currentColor(vec3 color,vec3 ink,float direction) {
    // Flow in the direction in which the channel carries a swimmer.
    // Keep rock pixels on mixed shore tiles dry.
    float blue=smoothstep(.04,.18,ink.b-ink.r)*smoothstep(.0,.08,ink.b-ink.g);
    highp vec2 q=waterPixel(worldPos.xz+worldOffset);
    if (direction>=36.) q=q.yx;
    if (direction==35. || direction==36.) q.x=-q.x;
    highp float t=waterTime();
    highp float u=q.x*1.25-t*1.5;
    float bend=sin(q.y*8.6+1.4*sin(q.y*3.1+t*turn*.25));
    float crest=sin(turn*u+1.13*bend);
    float broken=cos(q.y*13.7+u*turn*.5)+.57*sin(q.y*23.1-t*turn*.625);
    float tip=smoothstep(.72,1.13,.77*crest+.27*broken);
    return color+blue*(vec3(.026,.054,.062)*crest+vec3(.24,.278,.26)*tip);
}

vec4 streamColor() {
    // Carry glints along the ballistic arc. The narrowing tail has
    // shorter highlights, with a continuous blue filament beneath.
    float t=tileUV.x;
    float wave=cos(turn*fract(jetPhase(worldPos.xz)-2.*t));
    float glint=smoothstep(.14,.92,wave);
    float rim=smoothstep(-.42,.84,tileUV.y);
    float spray=smoothstep(.64,.99,t);
    float bead=2.*wave*wave-1.;
    vec3 core=mix(vec3(.25,.62,.885),vec3(.78,.932,1.),rim);
    float shine=mix(.13+.80*glint,.06+.94*smoothstep(.32,.92,bead),spray);
    return vec4(mix(core,vec3(.988,1.,1.),shine),1.);
}

vec4 splashColor(float k) {
    float age=clampArea.x;
    float r=length(tileUV);
    if (k==32.) {
        if (r>.94-.58*age*age) discard;
        return vec4(mix(vec3(.54,.824,1.),vec3(.986,1.,1.),.58+.42*tileUV.y),1.);
    }
    // A small turbulent centre and two outgoing, fading wave fronts.
    float crest=abs(fract(r*1.45-age+.5)-.5);
    float ring=(1.-smoothstep(.056,.178,crest))*(1.-smoothstep(.43,1.,r));
    float spray=1.-smoothstep(.13,.43,r+.059*sin(tileUV.x*15.+turn*age));
    // Static scenery writes opaque pixels. Thin the ring into the pool
    // as it spreads, without overwriting the surface inside the ring.
    float coverage=max(.82*ring,spray);
    if (coverage<.21) discard;
    return vec4(mix(vec3(.34,.729,.96),vec3(.99,1.,1.),coverage),1.);
}

vec3 bowlColor() {
    vec2 p=waterPixel(tileUV*2.24);
    float r=length(p);
    highp float t=waterTime()*turn;
    // The stone foot blocks the sky, the shallow rim catches more light.
    float a=sin(r*18.+t*.875+sin(p.x*7.+t*.25));
    float b=cos(p.y*17.-p.x*4.+t*.625+.89*sin(p.x*8.-t*.375));
    float gleam=smoothstep(1.38,1.88,b+.92*a);
    vec3 water=mix(vec3(.19,.486,.754),vec3(.304,.742,.901),smoothstep(.33,.71,r));
    water+=vec3(.05,.074,.083)*(.59*a+.81*b);
    return mix(water,vec3(.77,.942,1.),gleam*.83);
}

// Follow the same streaks from the shallows over the rounded lip.
// Upstream travel is negative, with the entry speed of the drop.
vec3 spillway(highp float x,highp float travel) {
    float streak=sin(x*12.7+.61*sin(x*4.3+travel*.25));
    float crest=smoothstep(.65,1.42,streak+.48*cos(1.5*travel+streak));
    return mix(vec3(.338,.704,.836),vec3(.68,.911,1.),crest);
}

// A broken line of foam rolls away from the contact edge. The fountain
// and the foot of a cliff use the same wash on different contours.
vec4 washColor(float depth,float churn,float roll,highp float t) {
    float d=depth+.17*churn;
    float froth=1.-smoothstep(.16,.54,d);
    float ripple=smoothstep(.46,.95,cos(d*10.4-t*1.625+roll));
    float foam=max(froth,ripple*(.65+.35*roll)*(1.-smoothstep(.38,1.,depth)));
    if (foam<.21) discard;
    return vec4(mix(vec3(.4,.787,.938),vec3(.942,.99,1.),foam),1.);
}

vec3 cascadeColor(float run,float thread,float surge,float trail,float lip,float mist,float foam,float bank) {
    float line=smoothstep(.26,.78,run+.26*trail);
    float crest=smoothstep(.54,.89,.45*thread+.30*surge+.25*trail);
    vec3 water=mix(vec3(.088,.383,.714),vec3(.43,.837,.985),.48+.43*run+.093*trail);
    water*=1.-.24*bank;
    water=mix(water,vec3(.565,.917,1.),.51*mist+.28*lip);
    float white=max(foam,max(.87*crest,line*(.53+.24*surge)+(.18+.19*surge)*lip));
    return mix(water,vec3(.926,.99,1.),white);
}

// A single patch of moving highlights continues from the flat surface
// onto the bend of every sheet. Both sides sample it in world space.
vec3 fountainPool(highp vec2 at,highp float travel,float r) {
    highp vec2 p=waterPixel(at);
    float wave=sin(21.*p.x+3.1*p.y+.84*cos(7.*p.y+travel*.75)-travel*.5);
    float crest=cos(24.6*p.y-5.8*p.x+.82*wave-travel*1.25);
    float eddy=sin(7.3*p.y-6.1*p.x+travel*1.625+wave);
    float source=1.-smoothstep(.0,.42,r+.092*wave+.07*eddy);
    float froth=smoothstep(.15,.98,.44*crest+.19*eddy+.72*source);
    vec3 water=mix(vec3(.24,.57,.832),vec3(.633,.898,1.),.54+.24*wave+.22*eddy);
    return mix(water,vec3(.977,1.,1.),froth);
}

vec4 fountainWater(float k) {
#ifdef COMPACT
    // The compact vertex stage reuses continuousXZ for light-map UVs.
    highp vec2 at=worldPos.xz+worldOffset;
#else
    highp vec2 at=continuousXZ;
#endif
    // Pressure varies around the rim and between the two lobby heads.
    highp float phase=dot(at,vec2(2.51,-3.67));
    highp float t=turn*waterTime()+phase*.3;
    if (k==38.) {
        float radius=length(tileUV);
        return vec4(fountainPool(at,t+turn*.73*(.5-radius),radius),1.);
    }
    highp vec2 q=waterPixel(tileUV*vec2(.75,1.25));
    highp float x=turn*q.x;
    float roll=sin(3.*x-.75*t+.69*sin(2.*x+t*.5));
    float churn=.6*roll+.4*sin(7.*x+t*1.25);
    if (k==40.) return washColor(tileUV.y,churn,roll,t);
    // Invert the arc length parameter d = (t + 2t²)/3.
    highp float flight=.25*(sqrt(1.+24.*q.y/1.25)-1.);
    highp float travel=t-turn*.66*flight;
    float strand=sin(2.65*x+phase+.76*sin(2.*x+travel*.375));
    float thread=cos(5.*x+1.12*strand-travel*.25);
    float surge=cos(travel*1.75+1.46*strand+.47*thread);
    float trail=sin(2.375*travel+2.*x+.62*strand);
    float run=.4*strand+.32*thread+.28*surge;
    float edge=min(tileUV.x,1.-tileUV.x);
    float bank=1.-smoothstep(.0,.13,edge);
    float lip=1.-smoothstep(.0,.24,abs(q.y-.07-.04*strand));
    float foot=1.-tileUV.y+.05*churn+.023*thread;
    float mist=1.-smoothstep(.01,.24,foot);
    float foam=1.-smoothstep(.01,.081,foot);
    vec3 water=cascadeColor(run,thread,surge,trail,lip,mist,foam,bank);
    if (tileUV.y<.23) water=mix(fountainPool(at,travel,.5),water,smoothstep(.0,.17+.056*strand,tileUV.y));
    return vec4(water,1.);
}

vec4 fallingWater(float k) {
    highp vec2 q=waterPixel(vec2(worldPos.x+worldOffset.x,tileUV.x));
    highp float x=q.x;
    highp float t=waterTime()*turn;
    // The downstream edge rolls over itself. The same white crest
    // continues into the pool and sheds short scalloped fronts.
    float roll=sin(14.1*x-t*.75+.87*sin(7.*x+t*.5));
    float churn=.6*roll+.4*sin(27.5*x+t*1.25);
    if (k==33.) return washColor(tileUV.y,churn,roll,t);
    // Solve distance = v0*t + g*t²/2. Details stretch and accelerate
    // as they descend. Each ribbon spans the entire drop, across tiles.
    float d=max(0.,q.y);
    highp float flight=.64*(sqrt(1.+2.5*d)-1.);
    highp float travel=t-turn*flight;
    highp float u=x+.042*sin(x*5.7+.375*travel);
    float strand=sin(u*12.7+.6*sin(4.3*u+travel*.25));
    float thread=cos(u*29.4+strand*1.18+travel*.25);
    float surge=cos(travel*1.5+1.43*strand+.52*thread);
    float trail=sin(travel*2.375+u*3.21+.62*strand);
    float run=.4*strand+.32*thread+.28*surge;
    float lip=1.-smoothstep(.0,.34,abs(q.y-.09-.044*strand));
    float foot=tileUV.y-d+.146*churn+.071*thread;
    float mist=1.-smoothstep(.07,.91,foot);
    float foam=1.-smoothstep(.09,.32,foot);
    float edge=min(clampArea.x,clampArea.y);
    float bank=1.-smoothstep(.0,.185,edge+.042*thread);
    vec3 water=cascadeColor(run,thread,surge,trail,lip,mist,foam,bank);
    if (clampArea.z>.5 && d<.5) {
        water=mix(spillway(x,travel),water,smoothstep(.0,.4+.087*strand,d));
    }
    return vec4(water,1.);
}

bool flowing(float k) {
    return k==17. || k==23. || k==24. || (k>=31. && k<=33.) || (k>=38. && k<=40.);
}
vec4 flowingWater(float k) {
    if (k==23.) return streamColor();
    if (k==24.) return vec4(bowlColor(),1.);
    if (k==31. || k==32.) return splashColor(k);
    if (k>=38.) return fountainWater(k);
    return fallingWater(k);
}

// Reach past the one-pixel ink border toward the light. Dark outline
// pixels keep their original colour, including the inner edges of hair.
vec3 rim(Image tex,vec2 uv,vec4 px) {
    vec2 stepUV=vec2(sign(sunSlope.x)*-clampArea.x,-clampArea.y);
    float edge=1.-min(Texel(tex,uv+vec2(2.*stepUV.x,0.)).a,Texel(tex,uv+vec2(0.,2.*stepUV.y)).a);
    float ink=smoothstep(.15,.43,max(px.r,max(px.g,px.b)));
    return vec3(1.,.84,.58)*(.24*edge*ink);
}
vec4 floorPose(Image tex,vec2 uv) {
    if (any(lessThan(uv,clampArea.xy)) || any(greaterThanEqual(uv,clampArea.zw))) discard;
    float alpha=Texel(tex,uv).a;
    if (alpha<.01) discard;
    float t=(uv.y-clampArea.y)/(clampArea.w-clampArea.y);
    return vec4(.06,.085,.12,alpha*tint.r*(.08+.34*t*t));
}
#endif
#ifdef COMPACT
extern Image contactMask;
mediump vec3 sunlight() {
    mediump float y=sunCoord.z;
    mediump vec2 mask=Texel(contactMask,sunCoord.xy).rg;
    mediump float raised=clamp((mask.g*10.+datum-y-.08)*6.,0.,1.);
    mediump float cover=mix(mask.r,raised,clamp(y*12.,0.,1.));
    return 1.-vec3(.67,.50,.27)*(cover*sunWeight);
}
// Swimmer ripples and reef foam, as drawn on desktop. ES2 has no fwidth
// for waveCell, so the foam snaps to whole world pixels instead.
vec4 waterMark(float k) {
    highp vec2 at=worldPos.xz+worldOffset;
    if (k==18.) {
        highp float edge=sin(tileUV.y*5.2-moment*4.+sin(dot(at,vec2(19.,4.))));
        if (edge<.07) discard;
        return vec4(.714,.914,.973,.60*edge);
    }
    highp vec2 q=(floor(at*20.+.5)-.5)/20.;
    highp float foam=sin(q.x*13.4+moment*2.7)+sin(q.y*21.3-moment*1.83);
    if (foam<-.62) discard;
    return vec4(vec3(.755,.906,1.)*(.96+.06*foam),1.);
}
extern Image ao;
extern Image radiance;
extern float lampPower;

extern float flashRadius;
extern vec2 gameSize;
#ifdef LIT_WINDOWS
extern vec3 windowInk;
extern vec3 windowLight;
extern float windowPower;
#endif
vec4 effect(vec4 col, Image tex, vec2 uv, vec2 screen) {
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
    if (nearLens(worldPos)) discard;
#endif
#ifdef OPAQUE_PASS
#ifndef DAYLIGHT
    if (flashRadius>=0. && length((screen/resolution-.5)*gameSize)>flashRadius) return vec4(0.,0.,0.,1.);
#endif
    mediump vec3 base=Texel(tex,tileUV).rgb*surface.z+(1.-surface.z);
    mediump float shade=Texel(ao,continuousXZ).r*surface.x+(1.-surface.x);
    mediump vec3 light=tint*shade*sunlight();
#ifdef DAYLIGHT
    return vec4(base*light,1.);
#else
    if (lampPower>0.) light+=Texel(radiance,continuousXZ).rgb*lampPower*(1.-surface.y);
#ifdef LIT_WINDOWS
    vec3 lit=mix(base*light+surface.y,windowLight,windowPower*(1.-smoothstep(.03,.14,distance(base,windowInk))));
    return vec4(lit,1.);
#else
    return vec4(base*light+surface.y,1.);
#endif
#endif
#else
    float k=floor(surface.w+.5);
    if ((k==21. || k==22. || k==28.) && surface.z<=0.) discard;
    if (k==7.) {
        float falloff=1.-dot(tileUV,tileUV);
        if (falloff<=0.) discard;
        return vec4(.06,.085,.12,.38*tint.r*falloff*falloff);
    }
    if (k==30.) return floorPose(tex,tileUV);
    if (flashRadius>=0. && length((screen/resolution-.5)*gameSize)>flashRadius) return vec4(0.,0.,0.,1.);
    if (flowing(k)) {
        vec4 water=flowingWater(k);
        vec3 light=mix(vec3(1.-surface.y),tint*sunlight(),.34);
        return vec4(water.rgb*light+surface.y,water.a*col.a);
    }
    highp vec2 coord=tileUV;
    bool pose=(k==4. || k==26.) && clampArea.x<0. && clampArea.y>0.;
    bool mark=k==13. || k==18.;
    bool flatColor=k<0. || k==11. || k==12.;
    vec4 px=mark ? waterMark(k) : (flatColor ? vec4(1.) : Texel(tex,pose ? coord : clamp(coord,clampArea.xy,clampArea.zw)));
    if (px.a<.007) discard;

    mediump float shade=Texel(ao,continuousXZ).r*surface.x+(1.-surface.x);
    mediump vec3 light=tint*shade*sunlight();
    if (lampPower>0.) light+=Texel(radiance,continuousXZ).rgb*lampPower*(1.-surface.y);
    if (mark) return vec4(px.rgb*light+surface.y,px.a*col.a);
    if (pose) px.rgb+=rim(tex,coord,px)*px.a;
    if (k>=34. && k<=37.) px.rgb=currentColor(px.rgb,px.rgb,k);
    return vec4(px.rgb*(light*(1./max(.05,px.a)))+surface.y,(k==-4. ? .52 : px.a)*col.a);
#endif
}
#else
extern highp vec2 sheetSize;
// Clamp all views of a face to the same part of the sheet. Atlas
// neighbours change on a patch rebuild. Half a texel of unguarded
// filtering changes colours in the reflected view, and alpha in the
// shadow pass, even when the main image samples the correct texel.
highp vec2 bounded(highp vec2 p) {
    highp vec2 lo=clampArea.xy*sheetSize,hi=clampArea.zw*sheetSize;
    highp vec2 inset=min(.5*(hi-lo),vec2(.50));
    return clamp(p,lo+inset,hi-inset)/sheetSize;
}
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
extern Image reflections;
extern Image shoreline;
extern highp Image shadows;
extern Image contactMask;
extern Image softMask;
extern Image ao;
extern float contactHeight;
extern Image radiance;
extern float lampPower;
extern highp vec4 gridBounds;
extern float indoors;
extern float dusk;
extern vec3 timeShade;
extern float cave;
extern vec2 focus;
extern bool removeForeground;
extern vec4 displayLight;
extern float backgroundFlash;
extern vec4 trayLight;
#ifdef LIT_WINDOWS
// Crystal's night palette leaves one ink bright, for lit windows only.
extern vec3 windowInk;
extern vec3 windowLight;
extern float windowPower;
#endif
// Preserve flat texels at native scale. Integrate just the fraction of a
// display pixel crossing a texel boundary, and fence it inside this face's
// source rectangle so a neighbouring atlas cell cannot tint the silhouette.
highp vec2 sharpPixel(highp vec2 uv,bool water) {
    // All horizontal water faces use one map pixel per source pixel.
    // Compute the sampling footprint in world space before adding the
    // integer sheet offset, which changes when a patch is rebuilt.
    // Keep every intermediate highp. Above 1024 atlas pixels, mediump
    // can round a half-texel inset onto a neighbouring grass or bank tile.
    highp vec2 mapped=uv*sheetSize;
    highp vec2 p=water ? continuousXZ*16. : mapped;
    highp vec2 halfStep=floor(p+.5);
    highp vec2 coverage=clamp(fwidth(p)*.90,vec2(.0001),vec2(1.));
    highp vec2 q=halfStep+clamp((p-halfStep)/coverage,vec2(-.5),vec2(.5));
    if (water) q+=floor(mapped-p+.5);
    return bounded(q);
}
// The same display pixel can cover a wave texel boundary on adjacent
// layouts. Integrate the narrow crossing instead of switching an entire
// scanline between samples when a coordinate rounds in either direction.
highp vec2 waveCell(highp float density) {
    highp vec2 sampleAt=continuousXZ*density;
    highp vec2 edge=floor(sampleAt+.5);
    highp vec2 span=clamp(.74*fwidth(sampleAt),vec2(.007),vec2(.78));
    return (edge-.5+clamp((sampleAt-edge)/span,vec2(-.5),vec2(.5)))/density;
}
highp vec2 reflectedUV(highp vec3 p) {
    highp vec2 d=turned(p.xz-centre);
    highp float lens=max(.25,1.-(d.y*camera.y-eyeLevel*camera.x)*camera.w);
    return vec2(.5,originY)+vec2(d.x,d.y*camera.x+eyeLevel*camera.y)*camera.z/(resolution*lens);
}
vec3 pool(vec3 albedo,highp vec3 p,vec3 pixelColor,float visibility,float clouds,vec4 guide,bool hasGuide) {
    // Limit the effect to water pixels. Many shoreline stamps also contain
    // grass, sand and cliff faces, which have to remain completely dry.
    float blue=smoothstep(.03,.135,pixelColor.b-pixelColor.g)*
               smoothstep(.08,.27,pixelColor.b-pixelColor.r);
    if (blue<.01) return albedo;
    if (!hasGuide) guide=Texel(shoreline,(p.xz-gridBounds.xy)/gridBounds.zw);
    float dist=guide.r*5.-.5;
    float shallows=1.-smoothstep(.07,1.93,dist);
    float fall=guide.g;
    highp vec2 q=waveCell(16.);
    float a=sin(q.x*4.74+q.y*15.22+moment*2.39+sin(q.y*4.3+moment*.66));
    float b=sin(q.x*3.1-q.y*8.6+moment*1.63+cos(q.x*2.73+moment*1.1));
    float c=cos(q.y*18.7+q.x*3.8-moment*2.5);
    float ripple=(.51*a+.31*b+.18*c);
    highp vec2 uv=reflectedUV(p);
    uv+=vec2(.028*b+.015*c,.057*a+.019*b)*camera.z/resolution;
    vec4 reflected=Texel(reflections,uv);
    float sky=.26+.74*clouds;
    vec3 glint=mix(vec3(.88,.965,1.),vec3(1.,.79,.52),dusk);
    vec3 poolTint=albedo*vec3(.785,1.02,1.01);
    poolTint=mix(poolTint,vec3(.235,.733,.77)*(.67+.39*visibility),shallows*.44);
    float shore=(1.-smoothstep(.015,.25,dist))*smoothstep(-.075,.042,dist+.029*a);
    poolTint+=vec3(.21,.35,.32)*shore*(.43+.4*visibility+.21*b);
    vec3 reflection=reflected.rgb*vec3(.68,.75,.86)+vec3(.044,.109,.18);
    // The mirror image is taken at ground level. On a pool in a raised
    // floor it would show that floor as a pale band across the water.
    reflected.a=clamp(reflected.a,0.,1.)*(1.-smoothstep(.4,.9,p.y));
    float glossy=.294+.13*guide.b+.05*ripple;
    poolTint=mix(poolTint,reflection,reflected.a*glossy*(1.-fall));
    float specular=smoothstep(.68,.97,ripple);
    poolTint+=glint*visibility*sky*(.54*specular+.047*ripple+.028)*(1.-.6*reflected.a);
    if (surface.w>33.5 && surface.w<37.5) poolTint=currentColor(poolTint,pixelColor,floor(surface.w+.5));
    // The existing shoreline mask reaches half a cell in each direction.
    // Only the south edge of an upper pool feeds the fall.
    if (fall>0. && fract(worldPos.z)>.5) {
        highp vec2 lip=waterPixel(vec2(continuousXZ.x,fract(worldPos.z)-1.));
        highp float travel=turn*(waterTime()-.8*lip.y);
        poolTint=mix(poolTint,spillway(lip.x,travel),.87*smoothstep(0.,.5,fall));
    }
    if (indoors>.5 && cave<.5) {
        // A tiled basin has different light from the open sea. Refract
        // the grout at sprite resolution beneath the moving reflection.
        vec2 tile=fract((q+vec2(.041*b,.039*a))*2.);
        vec2 line=min(tile,1.-tile);
        float grout=1.-smoothstep(.0,.072,min(line.x,line.y));
        float shimmer=1.-smoothstep(.08,.38,abs(a+.62*b-.49*c));
        vec3 bottom=albedo*vec3(.62,.95,1.08)+vec3(.006,.061,.084);
        bottom+=vec3(.058,.093,.092)*(shimmer*.66+grout*.55)*visibility;
        bottom=mix(bottom,vec3(.36,.8,.885),.32*shallows);
        bottom=mix(bottom,reflection,reflected.a*(.22+.073*ripple));
        poolTint=mix(bottom,poolTint,.32);
    }
    return mix(albedo,poolTint,blue);
}
// The prefiltered masks cache coverage at ground level. At any other
// height compare the same sun map against the actual receiving plane.
// The grid stays registered as the shadow centre moves by three texels.
// Use the finer grid on steep faces to avoid bleeding through thin walls.
extern highp float coverageTexel;
#ifdef RELIEF
// From relief.glsl: 3x3 texel blocks for the fine filter on the left, and
// 2x2 taps of the coarse one on the right.
extern highp Image relief;
// The highest that a block can stand above the receiving plane.
highp float above(highp vec2 block,highp vec2 toward,highp vec2 rise,highp float reach) {
    highp vec4 plane=Texel(relief,(block+.5)*coverageTexel*vec2(.5,1.));
    highp vec2 tilt=abs(plane.yz-rise);
    return plane.x+plane.w+reach*(tilt.x+tilt.y)+dot(rise,toward);
}
// True only if the filter below finds nothing above the receiver, where it
// always returns zero. Four blocks cover its sixteen taps. The caller stays
// .01 under the filter's threshold. Half floats round the greatest heights
// by up to .004, both in the map of planes and in the filter on phones.
bool sunlit(highp vec2 cell,highp vec2 start,bool wide,highp vec2 rise,highp float level) {
    highp vec2 block=start,middle=cell-start-.5;
    highp vec4 size=vec4(2.,2.,.5,256.);
    if (!wide) {
        block=floor(start/3.);
        middle=cell-3.*block-1.;
        size=vec4(1.,3.,1.,0.);
    }
    if (any(lessThan(block,vec2(0.))) || any(greaterThan(block+size.x,vec2(255.)))) return false;
    highp vec2 shift=vec2(size.w,0.);
    highp vec2 x=vec2(1.,0.),y=vec2(0.,1.);
    return above(block+shift,middle,rise,size.z)<=level
        && above(block+shift+size.x*x,middle-size.y*x,rise,size.z)<=level
        && above(block+shift+size.x*y,middle-size.y*y,rise,size.z)<=level
        && above(block+shift+size.x,middle-size.y,rise,size.z)<=level;
}
#endif
float surfaceShadow(highp vec2 uv,highp vec3 p,vec3 n) {
    vec3 sun=vec3(sunSlope.x,1.,sunSlope.y);
    float incidence=dot(n,sun);
    float bias=.008+.064*(1.-clamp(incidence*inversesqrt(1.+dot(sunSlope,sunSlope)),0.,1.));
    // ES mediump loses half-texel centres on the sun map.
    // A three-texel scroll must translate the kernel without changing its phase.
    highp float spacing=n.y>.85 ? coverageTexel : coverageTexel/3.;
    highp vec2 cell=uv/spacing-.5;
    // Keep the outer weight zero where a tap leaves the moving window.
    const int taps=4;
    const vec2 falloff=vec2(1./2.56,.25);
    highp vec2 start=floor(cell)-float(taps/2-1);
    vec2 offset=start-cell;
    float receiver=p.y;
    // On a slope, compare each sample at the plane's local height.
    vec2 rise=incidence>.25 ? -n.xz*(spacing*extent/incidence) : vec2(0.);
#ifdef RELIEF
    if (sunlit(cell,start,n.y>.85,rise,p.y-datum+bias+.014)) return 0.;
#endif
    vec2 total=vec2(0.);
    vec2 weight=vec2(0.);
    float softness=0.;
    float threshold=bias+.024;
    for (int j=0;j<taps;j++) {
        float fj=float(j);
        float dy=offset.y+fj;
        float dy2=dy*dy;
        float rowBase=receiver+rise.y*dy;
        for (int i=0;i<taps;i++) {
            float fi=float(i);
            float dx=offset.x+fi;
            float r2=dx*dx+dy2;
            if (r2>=4.) continue;
            highp vec2 at=start+vec2(fi,fj);
            vec2 w=max(vec2(0.),1.-r2*falloff);
            w*=w;
            weight+=w;
            float height=Texel(shadows,(at+.5)*spacing).r;
            float h=height*10.+datum-rowBase-rise.x*dx;
            if (h>threshold) {
                float covered=smoothstep(.024,.095,h-bias);
                total+=w*covered;
                softness+=w.y*covered*smoothstep(.10,2.4,h);
            }
        }
    }
    vec2 coverage=total/weight;
    return mix(coverage.x,coverage.y,softness/max(total.y,.001));
}
float shade(highp vec3 p,vec3 n,bool turf) {
    highp vec2 uv=.5+(p.xz-shadowCentre-p.y*sunSlope)/extent;
    if (max(abs(uv.x-.5),abs(uv.y-.5))>.496) return 0.;
    // Fade between the filtered ground mask and the raised receiver
    // over the first pixel of a slope instead of switching at its heel.
    if ((abs(p.y)<.001 && n.y>.999) || (turf && abs(p.y)<.0625 && n.y>.95)) {
        // The soft mask stores both coverage and coverage-weighted
        // softness. Empty ground must not shrink a tree's penumbra
        // as the receiver crosses the edge of its shadow.
        vec2 wide=Texel(softMask,uv).rg;
        float floorShade;
        if (wide.r>=.004 && wide.g>=wide.r) {
            floorShade=wide.r;
        } else {
            vec2 d=vec2(.030)/extent;
            float close=.25*(Texel(contactMask,uv+d).r+Texel(contactMask,uv-d).r
                +Texel(contactMask,uv+vec2(d.x,-d.y)).r+Texel(contactMask,uv-vec2(d.x,-d.y)).r);
            floorShade=mix(close,wide.r,wide.g/max(wide.r,.004));
        }
        if (abs(p.y)<.001) return floorShade;
        return mix(floorShade,surfaceShadow(uv,p,n),smoothstep(.001,.0625,abs(p.y)));
    }
    return surfaceShadow(uv,p,n);
}
float dapple(vec2 p) {
    vec2 q=p*vec2(.61,.83)+vec2(.037*moment,0.);
    float field=sin(q.x+sin(q.y*1.41))+sin(q.y*.86-q.x*.35)
        +.38*sin(q.x*3.2+q.y*2.6);
    return smoothstep(-1.6,1.4,field);
}
// Shared with flowing water, so falls in a cave dim with the pool below.
vec3 caveLight(vec3 p,float visibility,float incidence) {
    float radius=length((p.xz-focus)*vec2(.80,.92));
    // Cool fill keeps passages legible. Raking light across the rock
    // picks out the lip and casts shadows onto the lower floor.
    vec3 lantern=vec3(.59,.535,.41)*exp(-.060*radius*radius);
    return vec3(.27,.355,.53)+lantern*.74+(vec3(.48,.434,.337)+lantern*.14)*visibility*incidence;
}
// The light map stores the influence of actual apertures and
// fixtures, independent of screen position and shading of the sprite.
vec3 lampLight(highp vec3 p) {
    if (lampPower<=.001) return vec3(0.);
    return Texel(radiance,(p.xz-gridBounds.xy)/gridBounds.zw).rgb*lampPower*(1.-smoothstep(1.09,2.1,p.y));
}
#endif
#if defined(SUN_PASS) && defined(SOLID)
// Opaque art casts its whole outline. Only the height matters.
vec4 effect(vec4 col, Image tex, vec2 uv, vec2 screen) {
    return vec4(clamp((worldPos.y-datum)*.1,0.,1.),smoothstep(.04,.15,worldPos.y),0.,1.);
}
#else
vec4 effect(vec4 col, Image tex, vec2 uv, vec2 screen) {
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
    if (nearLens(worldPos)) discard;
#endif
    float k=floor(surface.w+.5);
    highp vec3 p=worldPos;
#ifdef SOLID
    // Only materials without holes, water or moving parts (Mesh.opaque).
    // With no discard, the GPU can skip every hidden pixel.
    const bool wet=false,actor=false,decal=false;
#else
    if (k==27.) k=0.;
    bool polished=k==25.;
    if (polished) k=5.;
#ifdef MIRROR_PASS
    if (k==26.) discard;
#endif
    if (k==26.) k=4.;
    bool ledgeFace=k==28.;
    if (ledgeFace) k=21.;
    bool enclosed=k==-2. || k==21. || k==22.;
    if(k==21.) k=0.;
    // The moving object atlas uses its own pixel scale and nearest
    // sampling. Only static terrain uses the map sheet's texel size.
    if(k==22.) k=16.;
    bool offshore=k==19.;
    bool pond=k==20.;
    if (offshore || pond || (k>=34. && k<=37.)) k=2.;
    bool wet=k==2.;
#endif
#if !defined(SUN_PASS) && !defined(MIRROR_PASS) && !defined(NO_SPRAY) && !defined(SOLID)
    if (flowing(k)) {
        if (removeForeground && p.y>.001 && p.z>focus.y+.08) discard;
        // The glints read local light from the filtered mask once. No
        // atlas lookup or per-fragment shadow kernel for fine spray.
        vec4 water=flowingWater(k);
        highp vec2 shadowUV=.5+(worldPos.xz-shadowCentre-worldPos.y*sunSlope)/extent;
        float visibility=1.-Texel(softMask,shadowUV).r;
        float sun=max(0.,dot(normalize(surface.xyz),normalize(vec3(sunSlope.x,1.,sunSlope.y))));
        vec3 light=mix(vec3(.74,.816,.93),vec3(1.02,1.01,1.),visibility*(.48+.52*sun));
        if (indoors<.5) light*=mix(vec3(1.),vec3(.854,.785,.926),dusk);
        else if (cave>.5) light=caveLight(p,visibility,sun)+lampLight(p);
        if (indoors<.5) light*=1.-timeShade;
        return vec4(mix(water.rgb*light,vec3(1.),backgroundFlash),water.a);
    }
#endif
    highp vec2 coord=tileUV;
#if defined(SOLID) && defined(GL_ES)
    // Every textured material here needs this. Under a condition, Mesa's ES
    // compiler rounds the coordinate to 16 bits.
    coord=sharpPixel(coord,false);
#else
    if (k>=0. && (k<4. || k==5. || k==6. || (k>=10. && k<15. && k!=13.))) {
#if defined(SUN_PASS) || defined(MIRROR_PASS)
        coord=bounded(coord*sheetSize);
#else
        coord=sharpPixel(coord,wet);
#endif
    }
#endif
#ifdef SOLID
    vec4 px=k<-.5 ? vec4(1.) : Texel(tex,coord);
#else
    // Contact shadows use local ellipse coordinates, independent of the atlas.
    if (k==7.) {
#if defined(SUN_PASS) || defined(MIRROR_PASS)
        discard;
#else
        float falloff=1.-dot(coord,coord);
        if (falloff<=0.) discard;
        return vec4(.06,.085,.12,.38*tint.r*falloff*falloff);
#endif
    }
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
    if (k==30.) return floorPose(tex,coord);
#endif
    vec4 px=(k<-.5 || k==13. || k==17. || k==18. || k==23. || k==24.) ? vec4(1.) : Texel(tex,coord);
#if !defined(SUN_PASS) && !defined(MIRROR_PASS)
    vec4 shoreGuide=vec4(0.);
    if (offshore) {
        shoreGuide=Texel(shoreline,(p.xz-gridBounds.xy)/gridBounds.zw);
        vec4 deep=Texel(tex,coord+vec2(16./sheetSize.x,0.));
        px=mix(px,deep,smoothstep(.103,.824,shoreGuide.a));
    } else if (pond) {
        // Remove the old fixed band, including subpixel blends of dark
        // and light blue. Leave bank, pebble and grass pixels unaltered.
        vec3 dark=Texel(tex,clampArea.xy+vec2(24.5,5.5)/sheetSize).rgb;
        vec3 light=Texel(tex,clampArea.xy+vec2(24.5,13.5)/sheetSize).rgb;
        vec3 axis=dark-light;
        float oldShade=clamp(dot(px.rgb-light,axis)/max(.0001,dot(axis,axis)),0.,1.);
        vec3 error=px.rgb-mix(light,dark,oldShade);
        float mask=1.-smoothstep(.0001,.0081,dot(error,error));
        px.rgb-=axis*(.96*mask*oldShade);
    }
#endif
#if !defined(SUN_PASS)
    // Only the outward faces of closed solids are visible. This applies
    // to the reflected camera, too. Otherwise the top of a footing can
    // fight the underside of its cap along the entire waterline.
    if (enclosed) {
        // A parallel camera has the same view direction at every point.
        vec3 eye=vec3(centre.x,eyeLevel,centre.y)*camera.w+vec3(viewTurn.x*camera.y,camera.x,(1.-viewTurn.y)*camera.y);
#ifdef MIRROR_PASS
        eye.y=-eye.y;
#endif
        if(dot(surface.xyz,eye-p*camera.w)<=0.) discard;
    }
#endif
#endif
    // Animated highlights follow the live art. Keep the original
    // palette on each petal when a flower sways off its printed base.
    if (k==11. || k==12.) {
        float glow=px.r>px.g ? .946+.119*px.g : .946;
        px=vec4(vec3(glow),1.);
    }
#ifndef SOLID
    bool actor=abs(k-4.)<.1;
    bool decal=(k>6.5 && k<9.5) || k==18.;
#endif
#ifdef MIRROR_PASS
    if (p.y<.024 || k==2. || k==17. || k==5. || decal || px.a<.6) discard;
    if (k==23.) return vec4(.66,.881,1.,.72);
    if (k==24.) return vec4(.26,.677,.89,1.);
    vec3 reflected=px.rgb*tint;
    if (k==1.) reflected*=vec3(.62,.85,.77);
    return vec4(reflected,clamp(.65+p.y*.43,0.,1.));
#elif defined(SUN_PASS)
    if (decal || px.a<.42 || k==13. || k==2. || k==5. || k==23. || k==24.) discard;
    return vec4(clamp((p.y-datum)*.1,0.,1.),smoothstep(.04,.15,p.y),0.,1.);
#else
#ifndef SOLID
    if (px.a<.007) discard;
    if (removeForeground && !ledgeFace && !actor && !decal && k!=3. && k!=5.
            && p.y>.001 && p.z>focus.y+.08) discard;
    if (k==18.) {
        float edge=sin(tileUV.y*5.2-moment*4.+sin(dot(continuousXZ,vec2(19.,4.))));
        if(edge<.07) discard;
        return vec4(.714,.914,.973,.60*edge);
    }
    if (k==13.) {
        highp vec2 q=waveCell(20.);
        float foam=sin(q.x*13.4+moment*2.7)+sin(q.y*21.3-moment*1.83);
        if (foam<-.62) discard;
        return vec4(vec3(.755,.906,1.)*(.96+.06*foam),1.);
    }
    if (k==9.) return vec4(px.rgb/max(.05,px.a),px.a);
#endif
    vec3 n=normalize(surface.xyz);
    vec3 sun=normalize(vec3(sunSlope.x,1.,sunSlope.y));
    vec3 base=px.rgb/max(.05,px.a)*tint;
    // Green highlight roll-off keeps mint grass and tree pixels distinct.
    bool ground=(k==5. || (wet && px.b-px.g<.04));
    if ((ground && indoors<.5) || k==1. || k==3.) {
        float grass=smoothstep(.03,.24,base.g-base.r)*smoothstep(.0,.13,base.g-base.b);
        float warmth=k==3. ? .48 : .82;
        base=mix(base,base*vec3(1.13,.91,.72)+vec3(.045,.015,.013),warmth*grass);
    }
    // The local light maps describe the playable deck. Below the rim,
    // use directional daylight and fade the streets toward the sky.
    bool below=streetDepth>0. && p.y<-.05;
    float incidence=max(dot(n,sun),0.);
    bool skipCaveShade=cave>.5 && indoors>.5 && !actor && !decal && !wet && incidence<=0.;
    float visibility=(below || skipCaveShade) ? 1. : max(0.,1.-shade(worldPos,n,k==5.));
    float direct=.22+.78*incidence;
    if (actor || decal) {
        direct=.88;
        visibility=.44+.56*visibility;
    }
    float clouds=1.;
    float fill=.94+.085*n.y;
    vec3 illumination;
    if (indoors<.5) {
        if (visibility>0. || wet) clouds=dapple(continuousXZ-p.y*sunSlope);
        // Open shade takes the blue of the sky, the sun stays golden. Light
        // that leaks around an occluder warms the soft rim of its shadow,
        // and sunlit ground reflects onto the faces standing over it.
        vec3 sky=mix(vec3(.300,.480,.730),vec3(.235,.305,.710),dusk)*fill;
        vec3 daylight=mix(vec3(1.030,.775,.385),vec3(1.370,.590,.110),dusk);
        illumination=sky+daylight*(visibility*direct*(.55+.57*clouds))
            +vec3(.30,.115,.0)*(visibility*(1.-visibility))+vec3(.060,.045,.012)*(1.-n.y);
    } else if (cave<.5) {
        illumination=vec3(.560,.600,.745)*fill+vec3(.530,.420,.230)*(visibility*direct)
            +vec3(.22,.09,.0)*(visibility*(1.-visibility));
    } else {
        illumination=caveLight(p,visibility,incidence);
    }
    vec2 localUV=(p.xz-gridBounds.xy)/gridBounds.zw;
    vec3 bounced=lampLight(p);
    if (indoors>.5) illumination+=bounced;
    if (actor) illumination=max(illumination,mix(vec3(.984,.952,.96),vec3(.95,.86,.906),dusk*(1.-indoors)));
    // Night dims the daylight. Street lamps, lit windows and the ground
    // and people in front of them keep their full strength.
    vec3 dayLeft=vec3(1.);
    if (indoors<.5) {
        dayLeft-=timeShade;
        illumination=illumination*dayLeft+bounced;
    }
    if (trayLight.w>0. || displayLight.w>0.) {
        vec3 a=p-displayLight.xyz, b=p-trayLight.xyz;
        illumination+=vec3(.045,.174,.26)*displayLight.w*exp(-dot(a,a)*.88)
            +vec3(.24,.119,.028)*trayLight.w*exp(-dot(b,b)*1.13);
    }
    // A footing can be under a pier, desk, step or another floor. Keep
    // contact shadows on their receiver. Vertical faces retain soft falloff.
    if (!below) {
        vec3 contact=Texel(ao,localUV).rgb;
        float obscured=0.;
        if (contact.r<1.) {
            float horizontal=smoothstep(.22,.88,n.y);
            float groundFalloff=horizontal>=1.
                ? 1.-smoothstep(.049,.193,p.y)
                : mix(exp(-max(0.,p.y)*2.21),1.-smoothstep(.049,.193,p.y),horizontal);
            obscured=(1.-contact.r)*groundFalloff;
        }
        if (contact.b>.001) {
            float alpha=1.-contact.g;
            float level=contactHeight*contact.b/max(.0039,alpha);
            float closeToSurface=1.-smoothstep(.037,.162,abs(p.y-level));
            obscured=max(obscured,alpha*closeToSurface);
        }
        illumination*=1.-obscured*(actor ? .14 : .78);
        if (p.y<datum) illumination*=max(.52,1.+(p.y-datum)*.37);
    } else {
        illumination*=.82+.18*smoothstep(0.,2.,-p.y);
    }
    if(k==1.) {
        base*=vec3(.76,.88,.84);
        base+=vec3(.012,.026,.067);
        illumination*=.73+.27*smoothstep(.70,3.01,p.y);
    }
    if(ground && indoors<.5) {
        float mint=smoothstep(.04,.2,base.g-base.r);
        base=mix(base, base*vec3(.92,.916,.82), .63*mint);
        illumination*=.924;
    }
    vec3 color=base*illumination+bounced*.098;
    if (actor && clampArea.x<0.) color+=rim(tex,coord,px)*(.45+.55*visibility);
    // Keep mullions, frames and lettering legible. Only glass in a front
    // elevation can emit light. The gradients follow the native shades.
    if (dusk>.5 && (k==14. || (k==10. && n.z>.89))) {
        float saturation=smoothstep(.18,.34,px.b-px.r);
        float glass=saturation*smoothstep(.62,.85,px.b)*smoothstep(.022,.118,px.b-px.g);
        if(k!=14.) glass*=smoothstep(.31,.40,px.r)*smoothstep(.55,.65,px.g);
        vec3 amber=mix(vec3(.98,.523,.214),vec3(1.56,1.27,.684),smoothstep(.45,.86,px.g));
        color=mix(color,amber,glass);
    }
    if (k==6. && indoors>.5) {
        float v=smoothstep(.57,.90,px.b);
        color+=vec3(.092,.127,.146)*v;
    }
    if(k==11. || k==12.) color=max(color,base*.86)*vec3(1.16,1.05,1.0);
    // Roll off like an exponential shoulder, without its three exps.
    vec3 excess=max(color-.70,vec3(0.));
    color=min(color,vec3(.70))+excess/(1.+2.1*excess);
    if (below) color=mix(color,vec3(.55,.69,.84)*dayLeft,.32*smoothstep(0.,streetDepth,-p.y));
#ifndef SOLID
    else if (wet) color=pool(color,p,px.rgb,visibility,clouds,shoreGuide,offshore);
    if (polished) {
        vec4 mirror=Texel(reflections,reflectedUV(p));
        float finish=mix(.237,.311,cave);
        vec3 reflection=mirror.rgb*mix(vec3(.79,.88,.84),vec3(.74,.87,1.),cave);
        color=mix(color,reflection,finish*mirror.a);
    }
#endif
    if (!actor && !decal && indoors<.5) {
        // Sun through leaves, with an aerial tint in the distance.
        float dist=centre.y-p.z;
        if (dist>3.) {
            float veil=smoothstep(3.,13.,dist)*.158;
            color=mix(color,mix(vec3(.70,.832,.855),vec3(.882,.62,.585),dusk)*dayLeft,veil);
        }
    }
#ifdef LIT_WINDOWS
    if (windowPower>0.) color=mix(color,windowLight,windowPower*(1.-smoothstep(.03,.14,distance(px.rgb,windowInk))));
#endif
    if (backgroundFlash>0. && !actor && !decal && k!=16.) color=mix(color,vec3(1.),backgroundFlash);
    return vec4(color,k==-4. ? .52 : px.a);
#endif
}
#endif
#endif
#endif
