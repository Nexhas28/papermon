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


def check_shader_equivalence():
    compiler = shutil.which("clang++")
    if not compiler:
        print("Skipping C++ shader equivalence checks (clang++ unavailable)")
        return

    def glsl_to_cpp(src):
        s = re.sub(r"\b(?:highp|mediump|lowp)\s+", "", src)
        s = re.sub(r"\bextern\s+[^;]+;\n?", "", s)
        s = re.sub(r"\bvec([234])\(", r"make\1(", s)
        s = re.sub(r"(?<![\w.])(\d+\.\d*|\.\d+)", r"\1f", s)
        return s

    air_src = (ROOT / "mods/papermon/air.glsl").read_text(encoding="utf-8")
    air_body = air_src[air_src.index("const int contactPairs"):]
    cov_src = (ROOT / "mods/papermon/coverage.glsl").read_text(encoding="utf-8")
    cov_body = cov_src[cov_src.index("vec4 effect("):]
    rel_src = (ROOT / "mods/papermon/relief.glsl").read_text(encoding="utf-8")
    rel_wide = rel_src.partition("#ifdef WIDE\n")[2].partition("#else\n")[0]
    rel_fine = rel_src.partition("#else\n")[2].partition("#endif")[0]
    cas_src = (ROOT / "mods/papermon/casters.glsl").read_text(encoding="utf-8")
    cas_body = cas_src[cas_src.index("vec4 effect("):]
    light_src = (ROOT / "mods/papermon/light.glsl").read_text(encoding="utf-8")
    surf_body = light_src[light_src.index("float surfaceShadow("):light_src.index("float dapple(")]
    surf_body = re.sub(r"#ifdef RELIEF\n.*?#endif\n", "", surf_body, flags=re.S)

    host = r"""
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
namespace parity {
typedef float vec2 __attribute__((ext_vector_type(2)));
typedef float vec3 __attribute__((ext_vector_type(3)));
typedef float vec4 __attribute__((ext_vector_type(4)));
static vec2 make2(float a) { return (vec2){a,a}; }
static vec2 make2(float a,float b) { return (vec2){a,b}; }
static vec3 make3(float a) { return (vec3){a,a,a}; }
static vec3 make3(float a,float b,float c) { return (vec3){a,b,c}; }
static vec4 make4(float a) { return (vec4){a,a,a,a}; }
static vec4 make4(float a,float b,float c,float d) { return (vec4){a,b,c,d}; }
static vec4 make4(vec2 a,float c,float d) { return (vec4){a.x,a.y,c,d}; }
static vec4 make4(float a,vec2 b,float d) { return (vec4){a,b.x,b.y,d}; }
static float abs(float a) { return std::fabs(a); }
static vec2 abs(vec2 a) { return __builtin_elementwise_abs(a); }
static vec3 abs(vec3 a) { return __builtin_elementwise_abs(a); }
static float floor(float a) { return std::floor(a); }
static vec2 floor(vec2 a) { return make2(std::floor(a.x),std::floor(a.y)); }
static vec2 mod(vec2 a,float b) { return make2(a.x-b*std::floor(a.x/b),a.y-b*std::floor(a.y/b)); }
static float sqrt(float a) { return std::sqrt(a); }
static float inversesqrt(float a) { return 1.f/std::sqrt(a); }
static vec2 inversesqrt(vec2 a) { return make2(1.f/std::sqrt(a.x),1.f/std::sqrt(a.y)); }
static float sin(float a) { return std::sin(a); }
static float cos(float a) { return std::cos(a); }
static float exp(float a) { return std::exp(a); }
static float min(float a,float b) { return a<b ? a : b; }
static float max(float a,float b) { return a>b ? a : b; }
static vec2 max(vec2 a,vec2 b) { return __builtin_elementwise_max(a,b); }
static vec3 max(vec3 a,vec3 b) { return __builtin_elementwise_max(a,b); }
static float clamp(float x,float lo,float hi) { return min(hi,max(lo,x)); }
static float dot(vec2 a,vec2 b) { return a.x*b.x+a.y*b.y; }
static float dot(vec3 a,vec3 b) { return a.x*b.x+a.y*b.y+a.z*b.z; }
static float length(vec2 a) { return std::sqrt(dot(a,a)); }
static float length(vec3 a) { return std::sqrt(dot(a,a)); }
static float mix(float a,float b,float t) { return a+(b-a)*t; }
static float smoothstep(float a,float b,float x) {
    float t=clamp((x-a)/(b-a),0.f,1.f);
    return t*t*(3.f-2.f*t);
}
static void require(bool ok,const char* what,float a,float b) {
    if (ok) return;
    std::printf("Shader parity failed: %s (got %.9g, ref %.9g, diff %.9g)\n",what,a,b,std::fabs(a-b));
    std::exit(1);
}
struct GridTex {
    int w,h;
    vec4 data[64][64];
};
typedef const GridTex& Image;
static vec4 Texel(Image f,vec2 uv) {
    float fx=clamp(uv.x*f.w-.5f,0.f,float(f.w-1));
    float fy=clamp(uv.y*f.h-.5f,0.f,float(f.h-1));
    int x0=int(std::floor(fx)),y0=int(std::floor(fy));
    int x1=x0+1<f.w ? x0+1 : x0,y1=y0+1<f.h ? y0+1 : y0;
    float tx=fx-x0,ty=fy-y0;
    vec4 a=f.data[y0][x0]+(f.data[y0][x1]-f.data[y0][x0])*tx;
    vec4 b=f.data[y1][x0]+(f.data[y1][x1]-f.data[y1][x0])*tx;
    return a+(b-a)*ty;
}
"""

    air_ns = f"""
namespace air_opt {{
static float originY=.5f,eyeLevel=0.f,datum=0.f,extent=32.f,moment=12.5f,outdoors=1.f;
static vec2 centre={{10.f,12.f}},origin={{4.f,6.f}},sunSlope={{-.84f,.48f}},shadowCentre={{10.f,12.f}};
static vec2 viewSize={{64.f,64.f}},viewTurn={{0.f,0.f}};
static vec4 camera={{.75f,.66f,32.f,.02f}};
static GridTex sunMap,geometry;
{glsl_to_cpp(air_body)}
}}
namespace air_ref {{
using air_opt::originY; using air_opt::eyeLevel; using air_opt::datum; using air_opt::extent;
using air_opt::moment; using air_opt::outdoors; using air_opt::centre; using air_opt::origin;
using air_opt::sunSlope; using air_opt::shadowCentre; using air_opt::viewSize; using air_opt::viewTurn;
using air_opt::camera; using air_opt::sunMap; using air_opt::geometry;
const int contactPairs=6,shaftSteps=6;
float depthAt(vec2 uv) {{
    float z=Texel(geometry,uv).r*2.f-1.f;
    return z>.9999f ? -28.f : z/(z*camera.w-.018f);
}}
float contact(vec2 uv,float depth,vec2 screen,float rayY) {{
    float scale=camera.z/max(.25f,1.f-depth*camera.w);
    vec2 grid=mod(floor(screen),2.f);
    float base=dot(grid,make2(.5f,.25f));
    float a=0.f;
    float angle0=base*2.39996323f;
    vec2 dir=make2(cos(angle0),sin(angle0));
    const float ca=-.73736888f,sa=.67549029f;
    float rad=.033f+.285f*base/float(contactPairs);
    const float radStep=.285f/float(contactPairs);
    for (int i=0;i<contactPairs;i++) {{
        vec2 delta=floor(dir*rad*scale+.5f);
        dir=make2(dir.x*ca-dir.y*sa,dir.x*sa+dir.y*ca);
        rad+=radStep;
        float r=length(delta)/scale;
        vec2 t=delta/viewSize;
        vec2 dz=make2(depthAt(uv-t),depthAt(uv+t))-depth;
        vec2 invLength=inversesqrt(make2(r*r+.00001f)+dz*dz);
        vec2 rise=dz*invLength;
        float crease=max(0.f,rise.x+rise.y-.055f);
        if (crease==0.f) continue;
        float peak=max(abs(dz.x),abs(dz.y));
        float range=1.f-smoothstep(.19f+r,.57f+r,peak);
        if (outdoors>.5f) {{
            vec2 offset=make2(-delta.y,delta.y)/scale;
            vec2 height=rayY*dz-camera.y*offset*(1.f-dz*camera.w*scale/camera.z);
            vec2 elevation=height*invLength;
            range*=smoothstep(.42f,.64f,max(elevation.x,elevation.y));
        }}
        a+=crease*range;
    }}
    return min(.32f,a*(.024f-.006f*outdoors)*(16.f/float(contactPairs)));
}}
vec4 effect(vec4 tint,Image depthImage,vec2 uv,vec2 screen) {{
    vec2 sampleUV=(floor(uv*viewSize)+.5f)/viewSize;
    vec2 plane=(sampleUV-make2(.5f,originY))*viewSize/camera.z;
    vec3 ray=make3(-plane.x*camera.w,camera.x+plane.y*camera.y*camera.w,camera.y-plane.y*camera.x*camera.w);
    vec3 atZero;
    atZero.x=centre.x+plane.x;
    float norm2=dot(camera.xy,camera.xy);
    ray.yz/=norm2;
    atZero.yz=make2(eyeLevel,centre.y)+plane.y*make2(-camera.y,camera.x)/norm2;
    float ts=viewTurn.x,tc=1.f-viewTurn.y;
    ray.xz=make2(tc*ray.x+ts*ray.z,-ts*ray.x+tc*ray.z);
    vec2 off=atZero.xz-centre;
    atZero.xz=centre+make2(tc*off.x+ts*off.y,-ts*off.x+tc*off.y);
    float depth=Texel(geometry,sampleUV).r*2.f-1.f;
    if (depth>.9999f) return make4(0.f,0.f,0.f,1.f);
    float t=depth/(depth*camera.w-.018f);
    float occlusion=contact(sampleUV,t,screen,ray.y);
    float encoded=t/32.f+.5f;
    if (outdoors<.5f) return make4(0.f,occlusion,encoded,1.f);
    vec3 p=atZero+ray*t;
    float span=clamp(3.60f+eyeLevel-p.y,0.f,3.85f);
    if (span==0.f) return make4(0.f,occlusion,encoded,1.f);
    vec3 march=ray*(span/(float(shaftSteps)*max(.36f,ray.y)));
    vec2 phase=mod(floor(screen),2.f);
    p+=march*(.125f+dot(phase,make2(.5f,.25f)));
    float integral=0.f;
    float drift=moment*.069f;
    vec2 q=p.xz-sunSlope*p.y;
    vec2 dq=march.xz-sunSlope*march.y;
    vec2 coord=.5f+(q-shadowCentre)/extent;
    vec2 dCoord=dq/extent;
    vec2 w=q+origin;
    for (int i=0;i<shaftSteps;i++) {{
        float blocker=Texel(sunMap,coord).r*10.f+datum;
        float clear=smoothstep(-.046f,.117f,p.y-blocker);
        if (clear>0.f) {{
            float plume=sin(w.x*2.35f+w.y+drift)+.61f*sin(w.x*3.48f-w.y*2.4f-drift)+.28f*sin(w.y*7.1f+w.x*7.9f+drift);
            float density=.36f+.64f*smoothstep(-.13f,1.61f,plume);
            integral+=clear*density*(1.f-smoothstep(2.28f,3.8f,p.y-eyeLevel));
        }}
        p+=march;
        coord+=dCoord;
        w+=dq;
    }}
    float distanceFactor=1.f-smoothstep(-6.f,4.7f,t)*.73f;
    float amount=integral*span*((.36f/float(shaftSteps))*distanceFactor);
    return make4(amount,occlusion,encoded,1.f);
}}
}}
"""

    aux_ns = f"""
namespace cov_opt {{
static float texel=1.f/64.f,diffusion=.48f,datum=-.5f;
static vec2 sunSlope={{-.84f,.48f}};
{glsl_to_cpp(cov_body)}
}}
namespace rel_wide_opt {{
static float texel=1.f/64.f;
{glsl_to_cpp(rel_wide)}
}}
namespace rel_fine_opt {{
static float texel=1.f/64.f;
{glsl_to_cpp(rel_fine)}
}}
namespace cas_opt {{
static GridTex heights,softMask,closeMask;
static vec3 window={{.1f,.2f,.5f}};
static float radius=.003f;
{glsl_to_cpp(cas_body)}
}}
namespace light_opt {{
static vec2 sunSlope={{-.84f,.48f}},shadowCentre={{10.f,12.f}};
static float coverageTexel=1.f/64.f,extent=32.f,datum=-.2f;
static GridTex shadows,softMask,contactMask;
{glsl_to_cpp(surf_body)}
}}
"""

    tests_main = r"""
static void run() {
    // 1. air.glsl parity across flat floors, slopes, cliffs, sky, indoors, outdoors, turned views.
    air_opt::geometry.w=air_opt::geometry.h=64;
    air_opt::sunMap.w=air_opt::sunMap.h=64;
    for (int y=0;y<64;y++) for (int x=0;x<64;x++) {
        float d=.5f;
        if (x<6 && y<6) d=1.f; // sky
        else if (x>20 && x<32 && y>20 && y<36) d=.46f+.0015f*(y-20); // raised block + crease
        else if (x>=40) d=.52f+.003f*(x-40)+.002f*(y-32); // sloped terrain
        else d=.55f; // flat floor
        air_opt::geometry.data[y][x]=make4(d,0.f,0.f,1.f);
        float h=((x+y)%9<3) ? .25f : 0.f;
        air_opt::sunMap.data[y][x]=make4(h,0.f,0.f,1.f);
    }
    for (float out : {0.f,1.f}) for (int turn : {0,1}) {
        air_opt::outdoors=out;
        air_opt::viewTurn=turn ? make2(.3420201f,.0603074f) : make2(0.f,0.f);
        for (int y=2;y<62;y+=3) for (int x=2;x<62;x+=3) {
            vec2 uv=make2((x+.5f)/64.f,(y+.5f)/64.f);
            vec2 sc=make2(float(x),float(y));
            vec4 got=air_opt::effect(make4(1.f),air_opt::geometry,uv,sc);
            vec4 ref=air_ref::effect(make4(1.f),air_opt::geometry,uv,sc);
            require(abs(got.x-ref.x)<5e-6f,"air.r",got.x,ref.x);
            require(abs(got.y-ref.y)<1e-6f,"air.g",got.y,ref.y);
            require(abs(got.z-ref.z)<1e-6f,"air.b",got.z,ref.z);
        }
    }
    // 2. coverage.glsl & relief.glsl parity across zero, low, medium and tall casters.
    GridTex hmap; hmap.w=hmap.h=64;
    for (int y=0;y<64;y++) for (int x=0;x<64;x++) {
        float h=0.f;
        if (x>=16 && x<32 && y>=16 && y<32) h=.005f*(x-16)+.02f*(y-16);
        else if (x>=40 && y>=40) h=((x*7+y*13)%11)*.04f;
        hmap.data[y][x]=make4(h,0.f,0.f,1.f);
    }
    for (float diff : {0.f,.48f}) {
        cov_opt::diffusion=diff;
        for (int y=1;y<63;y+=2) for (int x=1;x<63;x+=2) {
            vec2 uv=make2((x+.5f)/64.f,(y+.5f)/64.f);
            vec4 got=cov_opt::effect(make4(1.f),hmap,uv,make2(float(x),float(y)));
            float inc=inversesqrt(1.f+dot(cov_opt::sunSlope,cov_opt::sunSlope));
            float bias=.008f+.064f*(1.f-inc);
            vec2 ref=make2(0.f);
            for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) {
                float h=Texel(hmap,uv+make2(float(i),float(j))*cov_opt::texel).r*10.f+cov_opt::datum;
                float c=smoothstep(.024f,.095f,h-bias);
                float s=smoothstep(.10f,2.4f,h);
                ref+=c*(1.f-diff*s)*make2(1.f,s);
            }
            ref=ref/9.f;
            require(abs(got.x-ref.x)<1e-6f && abs(got.y-ref.y)<1e-6f,"coverage",got.x,ref.x);
        }
    }
    for (int y=1;y<60;y+=2) for (int x=1;x<60;x+=2) {
        vec2 uv=make2((x+.5f)/64.f,(y+.5f)/64.f);
        vec4 gw=rel_wide_opt::effect(make4(1.f),hmap,uv,make2(0.f));
        float t=rel_wide_opt::texel;
        vec4 h=make4(Texel(hmap,uv).r,Texel(hmap,uv+make2(3.f*t,0.f)).r,
            Texel(hmap,uv+make2(0.f,3.f*t)).r,Texel(hmap,uv+make2(3.f*t,3.f*t)).r);
        vec4 rw=10.f*make4(.25f*(h.x+h.y+h.z+h.w),.5f*(h.y+h.w-h.x-h.z),.5f*(h.z+h.w-h.x-h.y),.25f*abs(h.x+h.w-h.y-h.z));
        require(abs(gw.x-rw.x)<1e-6f && abs(gw.y-rw.y)<1e-6f && abs(gw.z-rw.z)<1e-6f && abs(gw.w-rw.w)<1e-6f,"relief wide",gw.w,rw.w);
        vec4 gf=rel_fine_opt::effect(make4(1.f),hmap,uv,make2(0.f));
        vec3 a=make3(Texel(hmap,uv+make2(-t,-t)).r,Texel(hmap,uv+make2(0.f,-t)).r,Texel(hmap,uv+make2(t,-t)).r);
        vec3 b=make3(Texel(hmap,uv+make2(-t,0.f)).r,Texel(hmap,uv).r,Texel(hmap,uv+make2(t,0.f)).r);
        vec3 c=make3(Texel(hmap,uv+make2(-t,t)).r,Texel(hmap,uv+make2(0.f,t)).r,Texel(hmap,uv+make2(t,t)).r);
        vec3 rows=make3(a.x+a.y+a.z,b.x+b.y+b.z,c.x+c.y+c.z);
        float mid=(rows.x+rows.y+rows.z)/9.f;
        vec2 rise=make2(a.z+b.z+c.z-a.x-b.x-c.x,rows.z-rows.x)/6.f;
        vec3 line=mid+make3(-rise.x,0.f,rise.x);
        a-=line-rise.y; b-=line; c-=line+rise.y;
        vec3 most=max(a,max(b,c));
        vec4 rf=10.f*make4(mid,rise,max(most.x,max(most.y,most.z)));
        require(abs(gf.x-rf.x)<1e-6f && abs(gf.y-rf.y)<1e-6f && abs(gf.z-rf.z)<1e-6f && abs(gf.w-rf.w)<1e-6f,"relief fine",gf.w,rf.w);
    }
    // 3. light.glsl surfaceShadow + shade tall-shadow fast path + casters.glsl parity.
    light_opt::shadows=hmap;
    light_opt::softMask.w=light_opt::softMask.h=64;
    light_opt::contactMask.w=light_opt::contactMask.h=64;
    cas_opt::heights=hmap;
    cas_opt::softMask.w=cas_opt::softMask.h=64;
    cas_opt::closeMask.w=cas_opt::closeMask.h=64;
    GridTex moving; moving.w=moving.h=64;
    for (int y=0;y<64;y++) for (int x=0;x<64;x++) {
        float w=(x<32) ? .6f : ((x<48) ? .4f : 0.f);
        float wg=(x<32) ? .6f : ((x<48) ? .2f : 0.f); // x<32: tall shadow (g==r); x<48: short shadow
        float cl=((x+y)%5)*.15f;
        light_opt::softMask.data[y][x]=cas_opt::softMask.data[y][x]=make4(w,wg,0.f,1.f);
        light_opt::contactMask.data[y][x]=cas_opt::closeMask.data[y][x]=make4(cl,0.f,0.f,1.f);
        moving.data[y][x]=make4((x==20)? .3f : 0.f,(x==20)? .5f : 0.f,0.f,1.f);
    }
    vec3 normals[]={make3(0.f,1.f,0.f),make3(0.f,.70710678f,.70710678f),make3(.6f,.8f,0.f)};
    for (vec3 n : normals) for (float py : {0.f,.03f,.5f,2.f}) for (int k=0;k<20;k++) {
        vec3 p=make3(2.f+k*.9f,py,4.f+k*.7f);
        float got=light_opt::shade(p,n,py<.06f);
        vec2 uv=.5f+(p.xz-light_opt::shadowCentre-p.y*light_opt::sunSlope)/light_opt::extent;
        float ref=0.f;
        if (max(abs(uv.x-.5f),abs(uv.y-.5f))<=.496f) {
            auto refSurf=[&]() {
                vec3 sun=make3(light_opt::sunSlope.x,1.f,light_opt::sunSlope.y);
                float inc=dot(n,sun);
                float bias=.008f+.064f*(1.f-clamp(inc/length(sun),0.f,1.f));
                float sp=n.y>.85f ? light_opt::coverageTexel : light_opt::coverageTexel/3.f;
                vec2 cell=uv/sp-.5f;
                vec2 start=floor(cell)-1.f;
                vec2 off=start-cell;
                vec2 rise=inc>.25f ? -n.xz*(sp*light_opt::extent/inc) : make2(0.f);
                vec2 tot=make2(0.f),wt=make2(0.f); float soft=0.f;
                for (int j=0;j<4;j++) for (int i=0;i<4;i++) {
                    vec2 tap=make2(float(i),float(j)),delta=off+tap;
                    float r2=dot(delta,delta);
                    if (r2>=4.f) continue;
                    vec2 w=max(make2(0.f),1.f-r2*make2(1.f/2.56f,.25f));
                    w*=w;
                    float h=Texel(light_opt::shadows,(start+tap+.5f)*sp).r*10.f+light_opt::datum-p.y-dot(rise,delta);
                    float c=smoothstep(.024f,.095f,h-bias);
                    wt+=w; tot+=w*c; soft+=w.y*c*smoothstep(.10f,2.4f,h);
                }
                vec2 cov=tot/wt;
                return mix(cov.x,cov.y,soft/max(tot.y,.001f));
            };
            if ((abs(p.y)<.001f && n.y>.999f) || (py<.06f && abs(p.y)<.0625f && n.y>.95f)) {
                vec2 wide=Texel(light_opt::softMask,uv).rg;
                vec2 d=make2(.030f)/light_opt::extent;
                float cl=.25f*(Texel(light_opt::contactMask,uv+d).r+Texel(light_opt::contactMask,uv-d).r
                    +Texel(light_opt::contactMask,uv+make2(d.x,-d.y)).r+Texel(light_opt::contactMask,uv-make2(d.x,-d.y)).r);
                float fl=mix(cl,wide.r,wide.g/max(wide.r,.004f));
                ref=abs(p.y)<.001f ? fl : mix(fl,refSurf(),smoothstep(.001f,.0625f,abs(p.y)));
            } else ref=refSurf();
        }
        require(abs(got-ref)<1e-6f,"light.shade",got,ref);
    }
    for (int y=2;y<62;y+=4) for (int x=2;x<62;x+=4) {
        vec2 uv=make2((x+.5f)/64.f,(y+.5f)/64.f);
        vec4 got=cas_opt::effect(make4(1.f),moving,uv,make2(0.f));
        vec2 d=make2(cas_opt::radius);
        vec2 actor=.25f*(Texel(moving,uv+d).rg+Texel(moving,uv-d).rg+Texel(moving,uv+make2(d.x,-d.y)).rg+Texel(moving,uv-make2(d.x,-d.y)).rg);
        vec2 at=uv*cas_opt::window.z+cas_opt::window.xy;
        vec2 wide=Texel(cas_opt::softMask,at).rg;
        float ground=mix(Texel(cas_opt::closeMask,at).r,wide.r,wide.g/max(wide.r,.004f));
        vec4 ref=make4(max(ground,actor.g),max(Texel(cas_opt::heights,at).r,actor.r),0.f,1.f);
        require(abs(got.x-ref.x)<1e-6f && abs(got.y-ref.y)<1e-6f,"casters",got.x,ref.x);
    }
}
}
int main() { parity::run(); }
"""

    with TemporaryDirectory() as folder:
        run = Path(folder)
        prog = run / "parity.cpp"
        prog.write_text(host + air_ns + aux_ns + tests_main, encoding="utf-8")
        subprocess.run([compiler, "-std=c++17", "-O1", "-w", prog, "-o", run / "parity"], check=True)
        result = subprocess.run([run / "parity"], text=True, stdout=subprocess.PIPE)
    if result.returncode:
        raise SystemExit(result.stdout or "Shader parity test crashed")


check_shader_equivalence()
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


def check_cathode(folder):
    root = ROOT / "mods/papermon"
    common = (root / "cathode.glsl").read_text(encoding="utf-8")
    output = (root / "cathode_output.glsl").read_text(encoding="utf-8")
    store = (root / "cathode_store.glsl").read_text(encoding="utf-8")
    for stage, variants in {
        "signal": ("LINES", "WEAVE", "WAVE", "WOVEN", "DOTS", "VIDEO", "LAID"),
        "veil": ("BACKDROP", "COVER", "VEIL"),
        "glass": ("GLASS", "LOAD"), "gun": ("GUN",), "tube": ("SCREEN", "BEAM", "SCAN"),
    }.items():
        code = (root / f"cathode_{stage}.glsl").read_text(encoding="utf-8")
        for variant in variants:
            frag = folder / f"cathode_{variant}.frag"
            for version, packed in (("300 es", False), ("330 core", False), ("300 es", True)):
                if variant == "LOAD" and not packed:
                    continue
                pair = packed and variant not in ("BACKDROP", "COVER", "SCREEN", "SCAN")
                prefix = header.replace("320 es", version) + f"#define {variant}\n"
                # LÖVE declares effect at the ES stage's default precision
                # before appending the mod's source. Check that boundary too.
                if version == "300 es":
                    prefix += pixel if not pair else "precision mediump float;\nvoid effect();\nout vec4 love_Canvases[2];\n"
                if packed:
                    prefix += "#define CATHODE_PACKED\n"
                prefix += """uniform highp vec4 love_ScreenSize;
#define love_PixelCoord vec2(gl_FragCoord.x, gl_FragCoord.y * love_ScreenSize.z + love_ScreenSize.w)
"""
                main = "void main() { effect(); }" if pair else """
uniform highp Image inputFrame;
out vec4 outPixel;
void main() { outPixel = effect(vec4(1.), inputFrame, vec2(.5), gl_FragCoord.xy); }
"""
                frag.write_text(prefix + (store if pair else output) + common + code + main, encoding="utf-8")
                result = subprocess.run([compiler, "-l", frag], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                if result.returncode:
                    raise SystemExit(f"Cathode {variant} on {version} packed={packed}\n{result.stdout}")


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
    check_cathode(run)
    for path in sorted((ROOT / "mods").glob("*/*.glsl")):
        if path.stem == "cathode" or path.stem.startswith("cathode_"):
            continue  # linked above with the common header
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
                check(run, path, flags + "#define SURVEY\n#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n")
            check_es2(run, path, "#define SURVEY\n#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n")
            for scan in (check, check_es2):
                scan(run, path, "#define SURVEY\n#define COMPACT\n#define OPAQUE_PASS\n#define LIT_WINDOWS\n")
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
            check(run, path, "#define SURVEY\n#define UPRIGHT_FOCUS\n")
            check(run, path, "#define SURVEY\n#define UPRIGHT_FOCUS\n#define RESOLVE_EDGES\n")
            check_es2(run, path, "#define SURVEY\n#define UPRIGHT_FOCUS\n")
        if path.name == "air.glsl":
            check(run, path, "#define SURVEY\n")
            check_es2(run, path, "#define SURVEY\n")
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
