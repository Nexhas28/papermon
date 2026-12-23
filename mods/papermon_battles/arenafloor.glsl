// Paint a floor once per scene, seen from straight above. Each texel is one
// square pixel of ground, so edges between materials step like tile art.
extern highp vec4 floorArea;
extern highp vec2 texels;
extern vec3 base;
extern vec3 deep;
extern vec3 bright;
extern vec3 path;
extern vec3 pathDeep;
extern vec3 pathBright;
extern float style;
extern vec4 trail;
#ifdef PIXEL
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
float bump(float at,float centre,float reach) { return clamp(1.-abs(at-centre)/reach,0.,1.); }
// Positive inside the worn path. trail: near half width, far half width,
// where the wide part ends, and the half width of the track beyond it.
float worn(highp vec2 p) {
    float open=smoothstep(3.6,6.4,p.y)*(1.-smoothstep(trail.z-.9,trail.z+.7,p.y));
    float centre=mix(-.05,.55,smoothstep(3.8,6.,p.y));
    float wide=mix(trail.x,trail.y,open);
    float beyond=smoothstep(trail.z-.6,trail.z+.8,p.y);
    centre=mix(centre,.55+.8*sin((p.y-trail.z)*.33),beyond);
    wide=mix(wide,trail.w,beyond);
    float ragged=(noise(p*1.15+3.)-.5)*1.25+(noise(p*2.7)-.5)*.55;
    return wide-abs(p.x-centre)+ragged;
}
// A woven rug with a border. inside is below zero, and lowest in the middle.
vec3 rug(highp vec2 p,highp vec2 cell,float inside) {
    highp vec2 knot=floor(cell/3.);
    vec3 c=mix(path,pathDeep,.5*mod(knot.x+knot.y,2.));
    if (inside>-.42 && inside<-.24) c=pathBright;
    if (inside>-.62 && inside<-.52) c=pathBright;
    float weave=abs(fract((abs(p.x-1.4)+abs(p.y-7.5))*.42)-.5);
    if (inside<-.8) c=mix(c,pathBright,.55*step(weave,.05));
    return c*(.95+.09*hash(cell));
}
vec4 effect(vec4 color,Image unused,vec2 coord,vec2 screen) {
    highp vec2 cell=floor(coord*texels);
    highp vec2 p=floorArea.xy+(cell+.5)/texels*floorArea.zw;
    vec3 c;
    if (style<.5) {
        // Lawn: broad patches, then small tufts of a few pixels each.
        float broad=noise(p*.62)*.6+noise(p*1.9+9.)*.4;
        c=mix(base*.93,base*1.07,smoothstep(.30,.70,broad));
        highp vec2 tile=floor(cell/vec2(6.,5.));
        highp vec2 at=cell-tile*vec2(6.,5.);
        highp vec2 jig=floor(vec2(hash(tile),hash(tile+41.))*vec2(3.,2.));
        at-=jig;
        float kind=hash(tile+7.);
        float mark=0.;
        if (kind<.62) mark=(at.x==0. && at.y>=0. && at.y<=1.) || (at.x==2. && at.y>=0. && at.y<=1.) || (at.x==1. && at.y==2.) ? 1. : 0.;
        else if (kind<.80) mark=at.y==1. && at.x>=0. && at.x<=2. ? 1. : 0.;
        vec3 ink=hash(tile+19.)<.56 ? deep : bright;
        c=mix(c,ink,mark*(.55+.35*hash(tile+3.)));
        c*=.975+.05*hash(cell);
        // Snap the border to blocks of four pixels.
        highp vec2 block=(floor(cell/4.)+.5)*4.;
        highp vec2 q=floorArea.xy+block/texels*floorArea.zw;
        float inside=worn(q);
        if (inside>0.) {
            float patchy=noise(floor(cell/3.)*.31)*.6+noise(floor(cell/2.)*.83+5.)*.4;
            c=mix(path,pathDeep,smoothstep(.52,.60,patchy)*.55);
            c=mix(c,pathBright,smoothstep(.40,.34,patchy)*.60);
            float grit=hash(cell+77.);
            c*=.965+.07*hash(floor(cell/2.)+31.);
            if (grit>.990) c=pathBright*1.10;
            if (grit<.008) c=pathDeep*.86;
            c*=mix(.80,1.,smoothstep(0.,.15,inside));
        } else {
            c=mix(c,bright,.40*smoothstep(-.22,0.,inside)*step(.35,hash(cell+5.)));
        }
    } else if (style<1.5) {
        // Cave rock: worn slabs with cracks between them.
        highp vec2 q=p*1.05+vec2(noise(p*1.3),noise(p*1.3+17.))*.9;
        highp vec2 i=floor(q);
        float first=9.,second=9.;
        highp vec2 owner=i;
        for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++) {
            highp vec2 o=i+vec2(float(x),float(y));
            highp vec2 r=o+.15+.7*vec2(hash(o),hash(o+13.))-q;
            float d=dot(r,r);
            if (d<first) { second=first;first=d;owner=o; }
            else if (d<second) second=d;
        }
        float crack=sqrt(second)-sqrt(first);
        c=mix(deep,base,.35+.65*hash(owner+3.));
        c=mix(c,bright,.32*step(.62,noise(floor(cell/2.)*.21)));
        c*=.93+.14*hash(floor(cell/2.));
        c*=mix(.62,1.,smoothstep(.03,.10,crack));
        c=mix(c,bright,.35*smoothstep(.10,.13,crack)*(1.-smoothstep(.13,.19,crack)));
        float inside=worn(p);
        c=mix(c,path*(.92+.16*hash(floor(cell/2.)+9.)),.55*smoothstep(-.2,.7,inside));
    } else if (style<2.5) {
        // Sand: long wind ripples, shells and wet ground near the water.
        float dune=noise(p*vec2(.35,.8));
        float ripple=sin(p.y*13.+3.5*noise(p*vec2(.7,1.1))+dune*4.);
        c=mix(base,bright,smoothstep(.35,.75,dune)*.55);
        c=mix(c,deep,smoothstep(.72,.80,ripple)*.34);
        c*=.965+.07*hash(cell);
        float grit=hash(cell+77.);
        if (grit>.9955) c=vec3(.96,.93,.88);
        if (grit<.004) c=deep*.8;
    } else if (style<3.5) {
        // Boards run away from the camera, with staggered ends.
        float row=floor(p.x/.52);
        float along=p.y+hash(vec2(row,2.))*3.1;
        float board=floor(along/3.1);
        vec2 at=vec2(p.x/.52-row,along/3.1-board);
        float grain=noise(vec2(p.x*34.,p.y*1.6)+hash(vec2(row,board))*50.);
        c=mix(deep,base,.45+.55*hash(vec2(row,board)));
        c=mix(c,bright,smoothstep(.58,.72,grain)*.38);
        c*=.95+.08*hash(cell);
        float gap=min(min(at.x,1.-at.x)*.52,min(at.y,1.-at.y)*3.1);
        c*=mix(.58,1.,step(.026,gap));
        if (trail.x>0.) {
            vec2 e=abs(p-vec2(1.4,7.5))-trail.xy;
            float inside=max(e.x,e.y);
            c=inside<0. ? rug(p,cell,inside) : c*mix(.78,1.,smoothstep(0.,.10,inside));
        }
    } else {
        // Tiles. trail gives the size of a painted court on top, or of a carpet
        // where its third number is not zero.
        highp vec2 q=p/1.05;
        highp vec2 i=floor(q);
        vec2 at=q-i;
        float odd=mod(i.x+i.y,2.);
        c=mix(base,deep,odd);
        c*=.965+.05*hash(i)+.03*hash(cell);
        float gap=min(min(at.x,1.-at.x),min(at.y,1.-at.y));
        c=mix(c*.80,c,step(.030,gap));
        c=mix(c,bright,.40*step(.030,gap)*(1.-step(.060,gap)));
        if (trail.z>0.) {
            vec2 e=abs(p-vec2(1.4,7.5))-trail.xy;
            float inside=max(e.x,e.y);
            c=inside<0. ? rug(p,cell,inside) : c*mix(.78,1.,smoothstep(0.,.10,inside));
        } else if (trail.x>0.) {
            highp vec2 r=(p-vec2(1.4,7.5));
            vec2 e=abs(r)-trail.xy;
            float inside=max(e.x,e.y);
            if (inside<0.) c=path*(.955+.05*hash(floor(cell/2.))+.05*noise(p*2.));
            float ring=abs(length(r)-1.55);
            bool line=abs(inside+.12)<.055 || (inside<0. && (abs(r.x+.0)<.05 && length(r)>1.55 || ring<.055));
            if (line) c=pathBright;
            if (inside<0. && ring>=.055 && length(r)<1.55) c=mix(c,pathDeep,.55);
        }
    }
    return vec4(c,1.);
}
#endif
