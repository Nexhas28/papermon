"""Check LÖVE shader stages and shared uniforms on OpenGL ES."""
from ctypes import c_float
from math import floor
from pathlib import Path
import re
import shutil
import struct
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]


def check_lighting_targets():
    # On Adreno 840 discarded R16F shadows flicker and discarded RGBA16F
    # air samples spread NaNs across the field in the lens pass.
    source = (ROOT / "mods/papermon/renderer.lua").read_text(encoding="utf-8")
    setup = source.partition("local function beginLighting(target)")[2].partition("\nend")[0]
    assert "G.setCanvas(target)" in setup and "if mobile then G.clear(0,0,0,1) end" in setup
    for target in ("shadow", "volume", "relief", "buffers.resolved"):
        assert f"beginLighting({target})" in source and f"overwrite({target})" not in source


def check_air_contact():
    # Opposite taps must pick equally distant texels, even when a pixel
    # in the quarter-size lighting pass falls between two depth samples.
    source = (ROOT / "mods/papermon/air.glsl").read_text(encoding="utf-8")
    body = "".join(source.partition("vec4 effect(")[2].split())
    assert "highpvec2sampleUV=(floor(uv*viewSize)+.5)/viewSize;" in body
    assert "plane=(sampleUV-" in body and "Texel(geometry,sampleUV)" in body
    assert "contact(sampleUV," in body

    def f(x):
        return c_float(x).value

    def taps(size, pixel, step, snap=True):
        uv = f((pixel + .5) / ((size + 3) // 4))
        if snap:
            uv = f((floor(f(uv * size)) + .5) / size)
        return tuple(floor(f(f(uv + f(d / size)) * size)) for d in (-step, 0, step))

    # Pixel 7 Pro. The original tap repeated the centre row on a flat floor.
    assert taps(1036, 153, 1, False) == (613, 613, 614)
    for size in (1036, 478, 1507, 696, 2340, 1080):
        for pixel in range(3, (size + 3) // 4 - 3):
            for step in (1, 2, 4, 8):
                lo, mid, hi = taps(size, pixel, step)
                assert lo == mid - step and hi == mid + step, (size, pixel, step, lo, mid, hi)


def check_lit_shortcut(source):
    # Surfaces proved lit skip the shadow filter. The proof reads rounded
    # heights, and phones round the receiver in the filter as well. Both
    # errors together must not hide a shadow that the filter would draw.
    limit = float(re.search(r"float covered=smoothstep\((\.\d+),", source)[1])
    proof = float(re.search(r"if \(sunlit\(.*,p\.y-datum\+bias\+(\.\d+)\)\) return 0\.;", source)[1])
    assert "clamp((p.y-datum)*.1,0.,1.)" in source, "Sun map heights must end at ten tiles"
    worst = max(abs(h - struct.unpack("<e", struct.pack("<e", h))[0]) for h in (i / 4096 for i in range(40961)))
    assert limit - proof > 2 * worst, (limit, proof, worst)


def check_water_lighting(source):
    # The compact effect once forced ripples and reef foam to an opaque,
    # lit white surface instead of drawing their animated cutouts.
    body = "".join(source.split())
    compact, _, full = body.partition("#ifdefCOMPACTexternImagecontactMask;")[2].partition("#elseexternhighpvec2sheetSize;")
    assert full, "Keep the terrain sheet size at highp precision"
    effect = compact.partition("vec4effect(")[2]
    mark = compact.partition("vec4waterMark(floatk){")[2].partition("externImageao;")[0]
    assert effect and mark, "Draw compact ripples and reef foam with waterMark"
    assert "boolmark=k==13.||k==18.;" in effect and "px=mark?waterMark(k):" in effect
    for line in effect.split(";"):
        assert not ("px=vec4(1.)" in line and ("k==13." in line or "k==18." in line)), line
    assert mark.count("discard") == 2 and "fwidth" not in mark and "highpvec2at=worldPos.xz+worldOffset" in mark
    # Lamps light the marks like the pool beneath them.
    lit = effect.partition("if(mark)returnvec4(px.rgb*light+surface.y,px.a*col.a);")
    assert lit[1] and "light+=Texel(radiance" in lit[0]

    # Desktop flowing water returned before the cave falloff and stayed lit
    # like daylight in dark caves. Both paths must share one cave term.
    flowing = full.partition("if(flowing(k)){")[2].partition("return")[0]
    assert "if(indoors<.5)light*=mix(vec3(1.),vec3(.854,.785,.926),dusk);" in flowing
    assert "elseif(cave>.5)light=caveLight(p,visibility,sun)+lampLight(p);" in flowing
    assert "illumination=caveLight(p,visibility,incidence);" in full
    assert "vec3bounced=lampLight(p);if(indoors>.5)illumination+=bounced;" in full
    # Night dims daylight only. Lamps join after it, or their pools turn blue.
    assert "dayLeft-=timeShade;illumination=illumination*dayLeft+bounced;" in full
    # The glow map stays unread by day, when it would only cost a lookup.
    assert "if(lampPower<=.001)returnvec3(0.);returnTexel(radiance," in full
    renderer = "".join((ROOT / "mods/papermon/renderer.lua").read_text(encoding="utf-8").split())
    lamps = renderer.partition("localfunctionlampPower()")[2].partition("localfunctionapplyMaterial(")[0]
    assert "ifnotgrid.outdoorthenreturn1end" in lamps and "ifcompactthenreturn0end" in lamps
    assert "returnTimeOfDay.lamps()" in lamps and 'send(shader,"lampPower",lampPower())' in renderer
    # tests/timeofday.lua checks that lamps stay off until the panes light up.
    assert "if(dusk>.5&&(k==14.||(k==10.&&n.z>.89)))" in full
    # World coordinates lose the light map's texels at mediump on ES.
    assert "vec3lampLight(highpvec3p)" in full
    assert full.count("exp(-.060*radius*radius)") == 1, "Keep one lantern falloff for every cave surface"


# Run the shipped lens filters on small synthetic frames. Clang's extended
# vectors accept its swizzles, so only constructors and literals need edits.
LENS_HOST = """
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
namespace edges {
typedef float vec2 __attribute__((ext_vector_type(2)));
typedef float vec3 __attribute__((ext_vector_type(3)));
typedef float vec4 __attribute__((ext_vector_type(4)));
static vec2 make2(float a) { return (vec2){a,a}; }
static vec2 make2(float a,float b) { return (vec2){a,b}; }
static vec3 make3(float a) { return (vec3){a,a,a}; }
static vec3 make3(float a,float b,float c) { return (vec3){a,b,c}; }
static vec4 make4(float a) { return (vec4){a,a,a,a}; }
static vec4 make4(float a,float b,float c,float d) { return (vec4){a,b,c,d}; }
static float abs(float a) { return std::fabs(a); }
static vec3 abs(vec3 a) { return __builtin_elementwise_abs(a); }
static vec4 abs(vec4 a) { return __builtin_elementwise_abs(a); }
static vec2 floor(vec2 a) { return make2(std::floor(a.x),std::floor(a.y)); }
static float max(float a,float b) { return a>b ? a : b; }
static vec2 max(vec2 a,vec2 b) { return __builtin_elementwise_max(a,b); }
static vec4 max(vec4 a,vec4 b) { return __builtin_elementwise_max(a,b); }
static float min(float a,float b) { return a<b ? a : b; }
static float step(float edge,float x) { return x<edge ? 0.f : 1.f; }
static float dot(vec3 a,vec3 b) { return a.x*b.x+a.y*b.y+a.z*b.z; }
static float dot(vec4 a,vec4 b) { return dot(a.xyz,b.xyz)+a.w*b.w; }
static float mix(float a,float b,float t) { return a+(b-a)*t; }
static vec4 smoothstep(float a,float b,vec4 v) {
    vec4 t=__builtin_elementwise_min(make4(1),max(make4(0),(v-a)/(b-a)));
    return t*t*(3.f-2.f*t);
}
static vec3 mix(vec3 a,vec3 b,float t) { return a+(b-a)*t; }
const int W=96,H=72;
struct Frame { vec3 at[H][W]; };
static Frame atmosphere;
static vec2 volumeSize={W,H};
static float mist=1,outdoors=0;
typedef const Frame& Image;
static const vec2 pixel={1.f/W,1.f/H};
static vec3 texel(Image f,int x,int y) {
    x=x<0 ? 0 : x>=W ? W-1 : x; y=y<0 ? 0 : y>=H ? H-1 : y;
    return f.at[y][x];
}
// The field canvas uses linear filtering. Pixel centres stay exact.
static vec4 Texel(Image f,vec2 uv) {
    float x=std::round((uv.x*W-.5f)*256.f)/256.f,y=std::round((uv.y*H-.5f)*256.f)/256.f;
    int i=std::floor(x),j=std::floor(y);
    vec3 c=mix(mix(texel(f,i,j),texel(f,i+1,j),x-i),mix(texel(f,i,j+1),texel(f,i+1,j+1),x-i),y-j);
    return make4(c.x,c.y,c.z,1.f);
}
"""
LENS_TESTS = """
static Frame in,out;
static void resolve() {
    for (int y=0;y<H;y++) for (int x=0;x<W;x++)
        out.at[y][x]=resolveEdge(in,make2((x+.5f)/W,(y+.5f)/H),in.at[y][x],1.f);
}
static int changed() {
    int n=0;
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) n+=gap(in.at[y][x],out.at[y][x])>0.f;
    return n;
}
static void require(bool ok,const char* what,float a,float b=0.f) {
    if (ok) return;
    std::printf("Lens filter: %s (%g, %g)\\n",what,a,b);
    std::exit(1);
}
static void run() {
    // Compare the grouped rows against independent taps on a slope with
    // a foreground depth discontinuity. Include clamped corners and haze.
    for (int y=0;y<H;y++) for (int x=0;x<W;x++)
        atmosphere.at[y][x]=make3((x%4)*.26f,(y%3)*.14f,.5f+((x<48 ? 0.f : 3.f)+.06f*(y%6))/32.f);
    for (int x : {0,47,48,95}) for (int y : {0,21,71})
        for (int i=0;i<16;i++) for (float z : {0.f,.21f,3.1f,9.f}) for (float blur : {0.f,.65f,1.f}) {
            vec2 uv=make2(x+(i%4+.5f)*.25f,y+(i/4+.5f)*.25f)/volumeSize;
            vec2 centre=uv*volumeSize;
            float air=0,occ=0,haze=0,sum=0;
            for (int v=y-2;v<=y+2;v++) for (int u=x-2;u<=x+2;u++) {
                vec3 q=texel(atmosphere,u,v);
                float w=max(0.f,1.f-.5f*abs(u+.5f-centre.x))*max(0.f,1.f-.5f*abs(v+.5f-centre.y));
                float t=min(1.f,max(0.f,(abs((q.b-.5f)*32.f-z)-.079f)/.227f));
                haze+=q.r*w;
                w*=1.f-t*t*(3.f-2.f*t);
                air+=q.r*w;occ+=q.g*w;sum+=w;
            }
            vec2 got=lightingAt(uv,z,blur);
            float expected=mix(.25f*haze,air/max(sum,.001f),min(sum,1.f)*(1.f-blur));
            require(abs(got.x-expected)<.00001f && abs(got.y-occ/max(sum,1.f))<.00001f,"depth leak",got.x,expected);
        }
    // Indoors the lens skips an empty neighbourhood. A single lit or
    // shaded texel anywhere in the 4x4 footprint must still be gathered.
    for (int x : {0,1,48,94,95}) for (int y : {0,1,36,70,71}) for (int channel=0;channel<2;channel++) {
        for (auto& row : atmosphere.at) for (vec3& q : row) q=make3(0.f,0.f,.5f);
        atmosphere.at[y][x]=make3(channel ? 0.f : .001f,channel ? .001f : 0.f,.5f);
        for (int j=-12;j<=12;j++) for (int i=-12;i<=12;i++) {
            vec2 uv=make2(x+.5f+i*.25f,y+.5f+j*.25f)/volumeSize;
            if (min(uv.x,uv.y)<0.f || uv.x>1.f || uv.y>1.f) continue;
            outdoors=1;
            vec2 full=lightingAt(uv,.05f,.4f);
            outdoors=0;
            vec2 got=lightingAt(uv,.05f,.4f);
            require(got.x==full.x && got.y==full.y,"skipped a lit texel",x+i*.25f,y+j*.25f);
            if (std::abs(i)<8 && std::abs(j)<8) require(got.x+got.y>0.f,"lost a lone texel",x+i*.25f,y+j*.25f);
        }
    }
    const vec3 wall={.82f,.84f,.85f},grass={.52f,.64f,.42f},ink={.10f,.12f,.24f};
    // Compare slanted walls with their exact pixel coverage, both bare and
    // with a dark outline three pixels wide. Average several offsets because
    // one near 45 degrees can fall on pixel centres and hide its coverage.
    for (bool outline : {false,true}) for (float slope : {.04f,.09f,.21f,.37f,.62f,.93f,1.f}) {
        float before=0.f,after=0.f,worst=0.f;
        for (int flip=0;flip<4;flip++) for (float offset : {.1f,.35f,.6f,.85f}) {
            static vec3 ideal[H][W];
            float lean=flip&2 ? -slope : slope,wide=3.f*std::sqrt(1.f+slope*slope);
            for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
                vec3 sum={0.f,0.f,0.f};
                for (int j=0;j<17;j++) for (int i=0;i<17;i++) {
                    float u=x+(i+.5f)/17.f-W*.5f,v=y+(j+.5f)/17.f-H*.5f;
                    float side=(flip&1 ? v-lean*u : u-lean*v)+offset;
                    vec3 c=side<=0.f ? grass : outline && side<=wide ? ink : wall;
                    sum+=c/289.f;
                    if (i==8 && j==8) in.at[y][x]=c;
                }
                ideal[y][x]=sum;
            }
            resolve();
            for (int y=20;y<H-20;y++) for (int x=20;x<W-20;x++) {
                float a=gap(in.at[y][x],ideal[y][x]),b=gap(out.at[y][x],ideal[y][x]);
                before+=a;after+=b;worst=max(worst,b-a);
            }
        }
        // Near 45 degrees every step is a single pixel, so less is recoverable.
        require(after<(slope<.9f ? .45f : .85f)*before,"left stair steps on a slope",slope,after/before);
        require(worst<.2f*gap(wall,outline ? ink : grass),"blended past a slope",slope,worst);
    }
    // Sprites and tiles are enlarged by whole or fractional ratios.
    for (float scale : {2.f,2.4f,3.f,4.f,4.5f,6.f}) for (int seed=1;seed<=24;seed++) {
        const vec3 paint[]={wall,grass,ink,{.86f,.31f,.27f},{.95f,.62f,.41f},{.33f,.32f,.55f}};
        static int art[H][W];
        unsigned r=seed*7919u;
        for (auto& row : art) for (int& c : row) { r=r*1103515245u+12345u;c=(r>>16)%(seed%2 ? 6 : 2); }
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) in.at[y][x]=paint[art[int(y/scale)][int(x/scale)]];
        resolve();
        require(changed()==0,"softened pixel art at scale",scale,changed());
    }
    // A level eave which turns into a gable stays crisp up to the corner.
    for (float slope : {.6f,1.f,1.7f}) for (int flip=0;flip<4;flip++) {
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
            float u=flip&1 ? y : x,v=flip&1 ? x : y;
            if (flip&2) u=71-u;
            in.at[y][x]=v>=30.f+max(0.f,(u-35.f)*slope) ? wall : grass;
        }
        resolve();
        int faded=0;
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
            int u=flip&1 ? y : x;
            if (flip&2) u=71-u;
            faded+=u<32 && gap(in.at[y][x],out.at[y][x])>0.f;
        }
        require(faded==0,"faded an eave beside a gable",slope,faded);
    }
    // Terrain texels already fade across a pixel, on slopes as well.
    for (float slope : {.09f,.21f,.37f}) for (int flip=0;flip<2;flip++) {
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
            float side=flip ? y-36.f-slope*(x-48.f) : x-48.f-slope*(y-36.f);
            in.at[y][x]=mix(grass,wall,min(1.f,max(0.f,side+.5f)));
        }
        resolve();
        float most=0.f;
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) most=max(most,gap(in.at[y][x],out.at[y][x]));
        require(most<.06f*gap(wall,grass),"softened a faded texel twice",slope,most);
    }
    // Straight edges, and texels which already fade over a pixel.
    for (float fade : {0.f,.3f,.5f,.8f}) for (int flip=0;flip<2;flip++) {
        for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
            int d=(flip ? y : x)-30;
            in.at[y][x]=d<0 ? wall : d>0 ? ink : mix(wall,ink,fade);
        }
        resolve();
        require(changed()==0,"moved a straight edge",fade,changed());
    }
}
}
int main() { edges::run(); }
"""


def check_datum(folder):
    # Every pass has to store and read shadow heights from the same level.
    # Otherwise rock below zero is clipped, or shaded by nothing at all.
    light = (folder / "light.glsl").read_text(encoding="utf-8")
    if "clamp((p.y-datum)*.1,0.,1.)" not in light or "result.z=.85-(p.y-datum)*.16;" not in light:
        raise SystemExit("Store sun map heights from the datum")
    reads = 0
    for name in ("light", "coverage", "air", "casters"):
        for line in (folder / (name + ".glsl")).read_text(encoding="utf-8").splitlines():
            if re.search(r"(?:\.r|height|mask\.g)\*10\.", line):
                reads += 1
                if "*10.+datum" not in line:
                    raise SystemExit(f"{name}.glsl reads a sun map height without the datum")
    if reads != 4:
        raise SystemExit(f"Expected 4 sun map reads, found {reads}")


def check_lens(source):
    # The indoor four-tap early-out relies on linear filtering of atmosphere.
    for path, outdoor in (
        ("mods/papermon/renderer.lua", "grid.outdoor"),
        ("mods/papermon/crystal_light.lua", "outdoors>.5"),
    ):
        text = "".join((ROOT / path).read_text(encoding="utf-8").split())
        assert f"if{'buffers' if 'renderer' in path else 'b'}.resolvedand{outdoor}then" in text
        assert f'localmode={outdoor}and"nearest"or"linear"' in text
    block = source.partition("#ifdef RESOLVE_EDGES\n")[2].partition("#endif")[0]
    assert "resolveEdge(" in block, "Keep the desktop outline filter in lens.glsl"
    body = source.partition("vec4 effect(")[2]
    assert "if (subject.z>=32.) sharp=resolveEdge(tex,uv,sharp,1.-defocus);" in body
    compiler = shutil.which("clang++")
    if not compiler:
        print("Skipping lens filter checks (clang++ unavailable)")
        return
    lighting = source[source.index("vec2 lightingAt("):source.index("#ifdef RESOLVE_EDGES")]
    block = re.sub(r"\bvec([234])\(", r"make\1(", lighting.replace("highp ", "") + block)
    block = re.sub(r"(?<![\w.])(\d+\.\d*|\.\d+)", r"\1f", block)
    with TemporaryDirectory() as folder:
        run = Path(folder)
        program = run / "lens.cpp"
        program.write_text(LENS_HOST + block + LENS_TESTS, encoding="utf-8")
        subprocess.run([compiler, "-std=c++17", "-O1", "-w", program, "-o", run / "lens"], check=True)
        result = subprocess.run([run / "lens"], text=True, stdout=subprocess.PIPE)
    if result.returncode:
        raise SystemExit(result.stdout or "Lens filter test crashed")


def check_arenalens_disk(source):
    match = re.search(r"const\s+highp\s+vec3\s+disk\[22\]\s*=\s*vec3\[22\]\((.*?)\);", source, re.S)
    assert match, "Keep precomputed vec3 disk[22] table in arenalens.glsl"
    entries = re.findall(r"vec3\(\s*([+-]?\d*\.?\d+)\s*,\s*([+-]?\d*\.?\d+)\s*,\s*([+-]?\d*\.?\d+)\s*\)", match.group(1))
    assert len(entries) == 22, f"Expected 22 Vogel disk entries, found {len(entries)}"
    ca, sa = -0.73737, 0.67549
    tx, ty = 1.0, 0.0
    for i, (sx, sy, sr) in enumerate(entries, start=1):
        tx, ty = tx * ca - ty * sa, tx * sa + ty * ca
        r = (i / 22.0) ** 0.5
        dx, dy, dr = float(sx), float(sy), float(sr)
        assert abs(dx - tx * r) < 1e-5 and abs(dy - ty * r) < 1e-5 and abs(dr - r) < 1e-5, (i, dx, dy, dr, tx * r, ty * r, r)


check_lighting_targets()
check_air_contact()
check_lens((ROOT / "mods/papermon/lens.glsl").read_text(encoding="utf-8"))
check_lit_shortcut((ROOT / "mods/papermon/light.glsl").read_text(encoding="utf-8"))
check_water_lighting((ROOT / "mods/papermon/light.glsl").read_text(encoding="utf-8"))
check_datum(ROOT / "mods/papermon")
check_arenalens_disk((ROOT / "mods/papermon_battles/arenalens.glsl").read_text(encoding="utf-8"))
assert "smoothstep(.40,.34," not in "".join((ROOT / "mods/papermon_battles/arenafloor.glsl").read_text(encoding="utf-8").split())
compiler = shutil.which("glslangValidator")
if not compiler:
    print("Skipping OpenGL ES shader checks (glslangValidator unavailable)")
    raise SystemExit(0)

# Mirror LÖVE's different stage defaults. ES 3.2 also reserves names
# such as 'patch' that older desktop shader profiles accept.
header = """#version 320 es
#define extern uniform
#define Image sampler2D
#define Texel texture
"""
vertex = """#define VERTEX
#define varying out
#define attribute in
in vec4 VertexTexCoord;
#line 1
"""
pixel = """#define PIXEL
precision mediump float;
#define varying in
vec4 effect(vec4, Image, vec2, vec2);
#line 1
"""


# Every program the renderer builds for the main view without COMPACT.
SCENES = [relief + flags for relief in ("", "#define RELIEF\n")
          for flags in ("", "#define NO_SPRAY\n", "#define NO_SPRAY\n#define SOLID\n")]


def check_es2(folder, shader, variant):
    # LÖVE uses GLSL ES 1.00 on older devices without GLSL 3.
    prefix = """#version 100
#define extern uniform
#define Image sampler2D
#define Texel texture2D
#extension GL_OES_standard_derivatives : enable
""" + variant
    source = shader.read_text(encoding="utf-8")
    frag = folder / (shader.stem + ".frag")
    frag.write_text(prefix + "#define PIXEL\nprecision mediump float;\n#line 1\n" + source + """
uniform Image sourceImage;
void main() { gl_FragColor=effect(vec4(1.),sourceImage,vec2(.5),gl_FragCoord.xy); }
""", encoding="utf-8")
    args = [compiler, "-l", frag]
    if "#ifdef VERTEX" in source:
        vert = folder / (shader.stem + ".vert")
        vert.write_text(prefix + "#define VERTEX\nattribute vec4 VertexTexCoord;\n#line 1\n" + source + """
void main() { gl_Position=position(mat4(1.),vec4(0.,0.,0.,1.)); }
""", encoding="utf-8")
        args.append(vert)
    result = subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if result.returncode:
        raise SystemExit(variant + result.stdout)

    # Vertex stages read no textures. ES 2 promises a fragment stage eight.
    result = subprocess.run([compiler, "-l", "-q", frag], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    textures = re.findall(r"^(\w+): .*type 8b5e", result.stdout, re.M)
    if result.returncode or not 1 <= len(textures) <= 8:
        raise SystemExit(f"{shader.name} {variant!r} needs {len(textures)} textures on ES 2: {textures}\n{result.stdout}")


def check(folder, shader, variant=""):
    source = variant + shader.read_text(encoding="utf-8")
    frag = folder / (shader.stem + ".frag")
    frag.write_text(header + pixel + source + "\nvoid main() {}\n", encoding="utf-8")
    args = [compiler, "-i", "-l", frag]
    if "#ifdef VERTEX" in source:
        vert = folder / (shader.stem + ".vert")
        vert.write_text(header + vertex + source + "\nvoid main() {}\n", encoding="utf-8")
        args.append(vert)
    result = subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if result.returncode:
        raise SystemExit(variant + result.stdout)

    # Identical scene and atmosphere inputs should stay still between frames.
    if shader.stem == "lens" and "'moment' ( uniform" in result.stdout:
        raise SystemExit("Keep animated lighting in the scene passes, out of the lens overlay")
    linked = result.stdout.partition("Linker Objects")[0]
    if shader.stem == "light" and "MIRROR_PASS" not in variant and not re.search(r"'datum' \( uniform", linked):
        raise SystemExit(f"{variant!r} never reads the datum that the renderer sends")

    # Linking alone accepts silent demotions to mediump between the world
    # varying and the shadow taps or wave phase. Check inferred ES types.
    if variant and variant != "#define COMPACT\n" and variant not in SCENES:
        return
    coordinates = {
        "light": {"waterPixel": ("p", "uv", "edge"), "currentColor": ("q", "t", "u"),
                  "fallingWater": ("q", "x", "t", "flight", "travel", "u"),
                  "fountainPool": ("at", "travel", "p"),
                  "fountainWater": ("at", "q", "x", "phase", "t", "flight", "travel")},
        "coverage": {"effect": ("at",)},
        "casters": {"effect": ("at",)},
        "air": {"effect": ("sampleUV", "depth", "p", "coord")},
        "lens": {"distanceAt": ("uv", "z"), "lightingAt": ("uv", "depth", "cell", "start", "mid", "x", "y")},
    }
    if shader.stem == "light" and variant == "#define COMPACT\n":
        coordinates["light"]["waterMark"] = ("at", "edge", "q", "foam")
    if shader.stem == "light" and "COMPACT" not in variant:
        # A half-texel inset can round onto the next tile on large ES atlases.
        coordinates["light"].update(bounded=("p", "lo", "hi", "inset"),
                                    sharpPixel=("uv", "mapped", "p", "halfStep", "coverage", "q"),
                                    waveCell=("sampleAt", "edge", "span"),
                                    reflectedUV=("p", "d", "lens"), pool=("p", "q", "uv"), effect=("coord", "p"))
        coordinates["light"].update(shade=("p", "uv"), surfaceShadow=("uv", "p", "spacing", "cell", "start", "at"))
        if "RELIEF" in variant:
            coordinates["light"].update(above=("block", "toward", "rise", "plane", "tilt"),
                                        sunlit=("cell", "start", "block", "middle", "rise", "level"))
        if "shade(worldPos," not in source:
            raise SystemExit("Pass the full-precision world position directly to shade")
    for function, names in coordinates.get(shader.stem, {}).items():
        body = result.stdout.partition("Function Definition: " + function + "(")[2].split("Function Definition:")[0]
        if function in ("bounded", "sharpPixel") and " global highp " not in body.partition("\n")[0]:
            raise SystemExit(f"{shader}: {function} must return highp coordinates")
        if "COMPACT" in variant and function in ("fountainPool", "fountainWater") and "'continuousXZ'" in body:
            raise SystemExit("Compact fountain sampled light-map UVs as world coordinates")
        for name in names:
            if not any(f"'{name}' ( {storage} highp " in body for storage in ("in", "temp")):
                raise SystemExit(f"{shader}: {function}.{name} must retain highp precision")


def check_flat_casters(folder):
    # The vertex stage drops floors and water from the sun map. The fragment
    # stage of SOLID keeps every one, and Indigo Plateau got false shadows.
    flat = {2, 5, 19, 20, 25, *range(31, 41)}
    source = (ROOT / "mods/papermon/light.glsl").read_text(encoding="utf-8")
    for variant in ("", "#define OPAQUE_PASS\n", "#define SUN_PASS\n", "#define SUN_PASS\n#define SOLID\n"):
        for version, start in (("ES 3.2", header + vertex), ("ES 2", "#version 100\n#define VERTEX\n")):
            vert = folder / "flat.vert"
            vert.write_text(start + variant + source, encoding="utf-8")
            built = subprocess.run([compiler, "-E", vert], text=True, stdout=subprocess.PIPE, check=True).stdout
            built = re.sub(r"(?m)^\s*#.*$", "", built)
            stage = "".join(built.split()).partition("vec4position(mat4tp,vec4vertex){")[2]
            assert stage, "Find the vertex stage of light.glsl"
            dropped = set()
            clip = re.match(r"if\(([^{};]*)\)returnvec4\(2\.,2\.,2\.,1\.\);", stage)
            if clip:
                rule = clip[1].replace("||", " or ").replace("&&", " and ").replace("Surface.w", "kind")
                dropped = {kind for kind in range(64) if eval(rule, {"kind": kind})}
            wanted = flat if "SUN_PASS" in variant else set()
            if dropped != wanted:
                raise SystemExit(f"light.glsl {variant!r} on {version} must drop kinds {sorted(wanted)}, not {sorted(dropped)}")


with TemporaryDirectory() as folder:
    run = Path(folder)
    check_flat_casters(run)
    for path in sorted((ROOT / "mods").glob("*/*.glsl")):
        check(run, path)
        if path.name == "light.glsl":
            for flags in SCENES[1:]:
                check(run, path, flags)
            check(run, path, "#define SUN_PASS\n")
            check(run, path, "#define SUN_PASS\n#define SOLID\n")
            check_es2(run, path, "#define SUN_PASS\n#define SOLID\n")
            for flags in SCENES:
                # The renderer leaves RELIEF out of these two on ES 2.
                if "SOLID" in flags or "RELIEF" not in flags:
                    check_es2(run, path, flags)
            # Crystal's lit windows, with the lens and on compact phones.
            for flags in ("#define RELIEF\n", ""):
                check(run, path, flags + "#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n")
            check_es2(run, path, "#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n")
            for scan in (check, check_es2):
                scan(run, path, "#define COMPACT\n#define OPAQUE_PASS\n#define LIT_WINDOWS\n")
            check(run, path, "#define MIRROR_PASS\n")
            for flags in ("", "#define OPAQUE_PASS\n", "#define OPAQUE_PASS\n#define DAYLIGHT\n"):
                variant = "#define COMPACT\n" + flags
                check(run, path, variant)
                check_es2(run, path, variant)
        if path.name == "relief.glsl":
            check(run, path, "#define WIDE\n")
        if path.name == "lens.glsl":
            check(run, path, "#define RESOLVE_EDGES\n")
            check_es2(run, path, "")
            # Crystal keeps tall fronts in focus, with and without the outlines.
            check(run, path, "#define UPRIGHT_FOCUS\n")
            check(run, path, "#define UPRIGHT_FOCUS\n#define RESOLVE_EDGES\n")
            check_es2(run, path, "#define UPRIGHT_FOCUS\n")
        if path.name == "arenalens.glsl":
            check(run, path, "#define GATHER\n")
            check_es2(run, path, "")
            check_es2(run, path, "#define GATHER\n")
        if path.name == "arena.glsl":
            check(run, path, "#define INSTANCED\n")
        if path.name == "tween.glsl":
            for variant in ("SPREAD", "TRUST", "MEND", "MOVE"):
                check(run, path, f"#define {variant}\n")
        if path.name == "battle.glsl":
            for variant in ("", "#define SCENE\n", "#define SPRITE\n", "#define SHADOW\n"):
                if variant:
                    check(run, path, variant)
                check_es2(run, path, variant)
print("OpenGL ES shaders passed")
