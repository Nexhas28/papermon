extern float originY;
extern float eyeLevel;
// Integrate sunlight through the small volume above each visible
// surface. The shafts move with the canopy and end at real occluders.
extern highp Image sunMap;
extern highp float datum;
extern highp Image geometry;
extern highp vec2 centre;
extern vec2 origin;
extern highp vec2 sunSlope;
extern highp vec2 shadowCentre;
extern highp vec2 viewSize;
extern highp vec4 camera;
// A battle view turned about its centre: sin, 1-cos (unset: not turned).
extern highp vec2 viewTurn;
extern highp float extent;
extern highp float moment;
extern float outdoors;

const int contactPairs=6;
const int shaftSteps=6;
#ifdef SURVEY
extern highp float depthScale;
#else
const highp float depthScale=.018;
#endif

highp float depthAt(highp vec2 uv) {
    highp float z=Texel(geometry,uv).r*2.-1.;
    return z>.9999 ? -28. : z/(z*camera.w-depthScale);
}
// Opposing depth samples cancel on a sloped plane. Avoid large steps
// across silhouettes. The four interleaved patterns together cover
// the contact area at a fraction of the cost of a full-resolution pass.
float contact(highp vec2 uv,highp float depth,vec2 screen,float rayY) {
    float scale=camera.z/max(.25,1.-depth*camera.w);
    float invScale=1./scale;
    float invScale2=invScale*invScale;
    highp vec2 invView=1./viewSize;
    float perspScale=camera.w*scale/camera.z;
    vec2 grid=mod(floor(screen),2.);
    float base=dot(grid,vec2(.5,.25));
    float a=0.;
    float angle0=base*2.39996323;
    vec2 dir=vec2(cos(angle0),sin(angle0));
    const float ca=-.73736888;
    const float sa=.67549029;
    float radPx=(.033+.285*base/float(contactPairs))*scale;
    float radPxStep=(.285/float(contactPairs))*scale;
    for (int i=0;i<contactPairs;i++) {
        vec2 delta=floor(dir*radPx+.5);
        dir=vec2(dir.x*ca-dir.y*sa,dir.x*sa+dir.y*ca);
        radPx+=radPxStep;
        highp vec2 t=delta*invView;
        vec2 dz=vec2(depthAt(uv-t),depthAt(uv+t))-depth;
        // f(x)=x/sqrt(a+x^2) is odd and increasing, so dz.x+dz.y<=0 implies
        // rise.x+rise.y<=0<.055 and zero crease on every flat floor or convex edge.
        if (dz.x+dz.y<=0.) continue;
        float r2=dot(delta,delta)*invScale2;
        vec2 invLength=inversesqrt(vec2(r2+.00001)+dz*dz);
        vec2 rise=dz*invLength;
        // Opposing samples on a plane cancel. Only a crease can darken it.
        float crease=max(0.,rise.x+rise.y-.055);
        if (crease==0.) continue;
        float r=sqrt(r2);
        float peak=max(abs(dz.x),abs(dz.y));
        if (peak>=.57+r) continue;
        float range=1.-smoothstep(.19+r,.57+r,peak);
        // A grassy incline meeting level ground is a crease in view
        // depth, but neither side obstructs the floor. Undo camera pitch
        // before testing the elevation angle of the higher sample.
        if (outdoors>.5) {
            vec2 offset=vec2(-delta.y,delta.y)*invScale;
            vec2 height=rayY*dz-camera.y*offset*(1.-dz*perspScale);
            vec2 elevation=height*invLength;
            range*=smoothstep(.42,.64,max(elevation.x,elevation.y));
        }
        a+=crease*range;
    }
    return min(.32,a*(.024-.006*outdoors)*(16./float(contactPairs)));
}

vec4 effect(vec4 tint, Image depthImage, vec2 uv, vec2 screen) {
    // Keep the centre and each opposing tap on the same texel phase.
    highp vec2 sampleUV=(floor(uv*viewSize)+.5)/viewSize;
#ifdef GL_ES
    // On ES, sample a volume texel once with the same coordinate
    // conversion as lightingAt. All sixteen depth comparisons stay live.
    if (outdoors<0.) return Texel(depthImage,sampleUV);
#endif
    highp float depth=Texel(geometry,sampleUV).r*2.-1.;
    if (depth>.9999) return vec4(0.,0.,0.,1.);
    highp float t=depth/(depth*camera.w-depthScale);
    // Indoors needs neither world rays nor camera inversion; compute rayY
    // outdoors only and defer the rest until after the contact loop.
    highp vec2 plane=vec2(0.);
    highp float invNorm2=0.;
    highp float rayY=0.;
    if (outdoors>.5) {
        plane=(sampleUV-vec2(.5,originY))*viewSize/camera.z;
        invNorm2=1./dot(camera.xy,camera.xy);
        rayY=(camera.x+plane.y*camera.y*camera.w)*invNorm2;
    }
    float occlusion=contact(sampleUV,t,screen,rayY);
    float encoded=t*.03125+.5;
    if(outdoors<.5) return vec4(0.,occlusion,encoded,1.);
    // Inverse of the field camera. The unit of t is positive view depth.
    highp vec3 ray=vec3(-plane.x*camera.w,rayY,(camera.y-plane.y*camera.x*camera.w)*invNorm2);
    highp vec3 atZero;
    atZero.x=centre.x+plane.x;
    // Parallel cameras can have independent floor and upright pitches.
    atZero.yz=vec2(eyeLevel,centre.y)+plane.y*vec2(-camera.y,camera.x)*invNorm2;
    // Back from a turned view into the world.
    if (viewTurn.x!=0. || viewTurn.y!=0.) {
        highp float ts=viewTurn.x,tc=1.-viewTurn.y;
        ray.xz=vec2(tc*ray.x+ts*ray.z,-ts*ray.x+tc*ray.z);
        highp vec2 off=atZero.xz-centre;
        atZero.xz=centre+vec2(tc*off.x+ts*off.y,-ts*off.x+tc*off.y);
    }
    highp vec3 p=atZero+ray*t;
    float span=clamp(3.60+eyeLevel-p.y,0.,3.85);
    // Above the shaft ceiling the integral has zero length. Keep contact
    // and depth, but skip all six sun samples and the moving plume.
    if (span==0.) return vec4(0.,occlusion,encoded,1.);
    highp vec3 march=ray*(span/(float(shaftSteps)*max(.36,ray.y)));
    // Stagger the samples across neighbouring rays. Advancing
    // every ray from its midpoint draws a repeated canopy silhouette
    // through the shafts. The lens combines all four phases by depth.
    vec2 phase=mod(floor(screen),2.);
    p+=march*(.125+dot(phase,vec2(.5,.25)));
    float integral=0.;
    highp float drift=moment*.069;
    highp vec2 q=p.xz-sunSlope*p.y;
    highp vec2 dq=march.xz-sunSlope*march.y;
    highp vec2 coord=.5+(q-shadowCentre)/extent;
    highp vec2 dCoord=dq/extent;
    highp vec2 w=q+origin;
    // Project every sample through the same shadow transform used on
    // surfaces. Texture space stays locked across a connected map edge.
    for (int i=0;i<shaftSteps;i++) {
        float blocker=Texel(sunMap,coord).r*10.+datum;
        float clear=smoothstep(-.046,.117,p.y-blocker);
        if (clear>0.) {
            float plume=sin(w.x*2.35+w.y+drift)
                       +.61*sin(w.x*3.48-w.y*2.4-drift)
                       +.28*sin(w.y*7.1+w.x*7.9+drift);
            float density=.36+.64*smoothstep(-.13,1.61,plume);
            integral+=clear*density*(1.-smoothstep(2.28,3.8,p.y-eyeLevel));
        }
        p.y+=march.y;
        coord+=dCoord;
        w+=dq;
    }
    float distanceFactor=1.-smoothstep(-6.,4.7,t)*.73;
    float amount=integral*span*((.36/float(shaftSteps))*distanceFactor);
    return vec4(amount,occlusion,encoded,1.);
}
