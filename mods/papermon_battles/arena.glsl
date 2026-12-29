// Battle scenes. Models are lit by one sun or lamp, a sky colour from above
// and a floor colour from below. The red and green channels of the shadow map
// hold the height of the tallest thing on each ray towards the light.
extern highp float moment;
extern bool shadowPass;
varying highp vec3 world;
varying mediump vec3 facing;
varying mediump vec4 paint;
varying highp vec4 uvShadow;
extern highp vec3 toLight;
extern highp vec4 mapArea;
#ifdef VERTEX
attribute vec4 Surface;
attribute vec4 Pigment;
#ifdef INSTANCED
attribute vec4 site;
attribute vec4 pose;
attribute vec4 tone;
#else
extern vec4 site;
extern vec4 pose;
extern vec4 tone;
#endif
extern vec4 lens;
vec4 position(mat4 tp,vec4 vertex) {
    vec3 size=vec3(pose.x,pose.y,pose.x);
    float s=sin(pose.z),c=cos(pose.z);
    vec3 p=vertex.xyz*size;
    p=vec3(p.x*c+p.z*s,p.y,p.z*c-p.x*s)+site.xyz;
    if (shadowPass) {
        world=p;
        facing=vec3(0.,1.,0.);
        paint=vec4(0.);
        vec2 at=(p.xz-p.y*toLight.xz/toLight.y-mapArea.xy)/mapArea.zw;
        uvShadow=vec4(0.,0.,at);
        vec4 clip=tp*vec4(at,0.,1.);
        clip.z=.95-p.y*.11;
        return clip;
    }
    vec3 n=Surface.xyz/size;
    facing=normalize(vec3(n.x*c+n.z*s,n.y,n.z*c-n.x*s)+vec3(0.,1e-5,0.));
    paint=vec4(Pigment.rgb*tone.rgb,Surface.w);
    float wind=Pigment.a*tone.a;
    if (wind>0.) {
        float gust=sin(moment*1.15+p.x*.55+p.z*.35)+.45*sin(moment*2.7+p.x*1.7-p.z*1.1);
        p.x+=gust*wind;
        p.y-=abs(gust)*wind*.12;
    }
    world=p;
    highp vec2 shadowAt=(p.xz-p.y*toLight.xz/toLight.y-mapArea.xy)/mapArea.zw;
    uvShadow=vec4(VertexTexCoord.xy,shadowAt);
    // lens: focal length, horizon row, centre column, camera height.
    highp float d=p.z;
    vec4 clip=tp*vec4(lens.z*d+lens.x*p.x,lens.y*d-lens.x*(p.y-lens.w),0.,d);
    clip.z=1.0345*d-2.034;
    return clip;
}
#endif
#ifdef PIXEL
extern Image heights;
extern Image floorArt;
extern highp vec4 floorArea;
extern vec3 sunColor;
extern vec3 skyColor;
extern vec3 bounceColor;
extern vec3 hazeColor;
extern vec4 haze;
extern vec4 focus;
extern vec3 zenith;
extern vec3 cloudColor;
extern vec3 mossColor;
extern float lichen;
highp float hash(highp vec2 p) {
    highp vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise(highp vec2 p) {
    highp vec2 i=floor(p);
    vec2 f=p-i;
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
float cover(highp vec2 at,float y) {
    vec2 stored=Texel(heights,at).rg;
    float h=dot(stored,vec2(8.,8./255.));
    return smoothstep(.03,.14,h-y);
}
float lit(highp vec3 p,highp vec2 at) {
    if (p.y>=7.94) return 1.;
    vec2 edge=abs(at-.5);
    if (max(edge.x,edge.y)>.497) return 1.;
    const highp float e=1.3/1024.;
    float y=p.y+.02,s=cover(at,y)*2.;
    s+=cover(at+vec2(e,e*.4),y)+cover(at+vec2(-e*.4,e),y);
    s+=cover(at-vec2(e,e*.4),y)+cover(at+vec2(e*.4,-e),y);
    s+=cover(at+vec2(e*2.2,-e*1.6),y)+cover(at+vec2(-e*1.6,-e*2.2),y);
    s+=cover(at+vec2(-e*2.2,e*1.6),y)+cover(at+vec2(e*1.6,e*2.2),y);
    return 1.-s*.1;
}
vec3 sky(highp vec2 q) {
    // q: screen fractions, 0 at the horizon and 1 at the top of the safe area.
    vec3 c=mix(hazeColor,zenith,smoothstep(-.05,.95,q.y));
    if (q.y<=-.02) return c;
    highp float qy=max(q.y,0.);
    highp vec2 p=vec2(q.x*2.1/(.42+.75*qy),2.3/(.36+qy))+vec2(moment*.006,0.);
    float n=noise(p*1.3)*.52+noise(p*2.9+7.)*.27;
    if (n<.2599) return c;
    n+=noise(p*6.1+3.)*.14;
    if (n<.3999) return c;
    n+=noise(p*12.7)*.07;
    float shape=smoothstep(.47,.66,n);
    if (shape<=0.) return c;
    float glow=n>=.85 ? 1. : smoothstep(.45,.85,n+.12*noise(p*4.+vec2(.3,-.4)));
    shape*=smoothstep(-.02,.22,q.y)*(1.-.75*smoothstep(.62,1.05,q.y));
    return mix(c,cloudColor*mix(.92,1.06,glow),shape*.92);
}
vec4 effect(vec4 color,Image unused,vec2 coord,vec2 screen) {
    if (shadowPass) {
        float h=clamp(world.y,0.,7.99)*(255./8.);
        return vec4(floor(h)*(1./255.),fract(h),0.,1.);
    }
    float kind=floor(paint.a+.5);
    highp vec2 uv=uvShadow.xy;
    if (kind==5.) return vec4(sky(uv),1.);
    vec3 albedo=paint.rgb,n=normalize(facing);
    highp vec2 spot=world.xz;
    float gloss=0.;
    if (kind==4.) {
        albedo=Texel(floorArt,(spot-floorArea.xy)/floorArea.zw).rgb;
    } else if (kind==1.) {
        float grain=noise(uv*vec2(9.,5.))*.6+noise(uv*vec2(23.,11.))*.4;
        albedo*=.80+.40*grain;
    } else if (kind==2.) {
        highp vec2 cell=floor(uv*vec2(17.,17.));
        float streak=hash(vec2(cell.x,floor(cell.y*.22+hash(vec2(cell.x,3.))*5.)));
        float speck=hash(cell+11.);
        albedo*=.72+.36*floor(streak*3.99)/3.+.16*step(.83,speck)-.20*step(speck,.11);
    } else if (kind==3.) {
        highp vec2 q=vec2(world.x+world.z*.7,world.y*1.15+world.z*.45);
        float grain=noise(q*3.1)*.55+noise(q*9.7)*.30+noise(q*27.)*.15;
        albedo*=.74+.52*grain;
        float moss=n.y<.0499 ? 0. : smoothstep(.48,.62,n.y*.8+.62*noise(floor(q*24.)*(2.6/24.)+5.)-.18);
        if (moss>0.) albedo=mix(albedo,mossColor*(.72+.56*grain),moss*.85);
        if (lichen>0. && moss<1.) {
            float crust=noise(floor(q*22.)*(6.1/22.)+21.);
            albedo=mix(albedo,albedo*1.45+.05,step(.87,crust)*lichen*(1.-moss)*.8);
        }
    } else if (kind==7.) {
        // Open water: broad swell, square ripples and glints.
        highp vec2 cell=floor(spot*13.)*(1./13.);
        float swell=noise(cell*vec2(.9,2.1)+vec2(moment*.10,moment*.16));
        float chop=noise(cell*vec2(2.9,7.6)+vec2(-moment*.22,moment*.34));
        float ripple=smoothstep(.60,.64,chop*.7+swell*.45);
        albedo=mix(paint.rgb*.80,paint.rgb*1.12,swell);
        albedo=mix(albedo,paint.rgb*1.26+.04,ripple*.7);
        gloss=smoothstep(.86,.89,chop*.72+swell*.42);
    }
    float d=world.z;
    if (kind==8.) {
        vec3 ec=albedo;
        if (d>haze.y && haze.x>0.) ec=mix(ec,hazeColor,haze.x*.35*(1.-exp(-(d-haze.y)*haze.z)));
        return vec4(ec,max(smoothstep(focus.x,focus.y,d),1.-smoothstep(focus.z,focus.w,d)));
    }
    float turn=dot(n,toLight);
    if (kind==1. || kind==6.) turn=turn*.72+.28;
    float light=(turn>0. || kind==1. || kind==6. || gloss>0.) ? lit(world,uvShadow.zw) : 0.;
    vec3 shade=mix(bounceColor,skyColor,.5+.5*n.y);
    vec3 c=albedo*(shade+sunColor*max(turn,0.)*light);
    // Sunlight shining through thin leaves.
    if (kind==1. || kind==6.) c+=albedo*sunColor*vec3(.34,.40,.12)*max(-turn,0.)*light;
    c+=vec3(1.,1.,.96)*gloss*.55*light;
    if (d>haze.y && haze.x>0.) {
        float mist=haze.x*(1.-exp(-(d-haze.y)*haze.z))*exp(-max(0.,world.y)*haze.w);
        c=mix(c,hazeColor,mist);
    }
    // The lens reads its blur radius from alpha.
    float blur=max(smoothstep(focus.x,focus.y,d),1.-smoothstep(focus.z,focus.w,d));
    return vec4(c,blur);
}
#endif
