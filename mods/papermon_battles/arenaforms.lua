-- Models for the battle scenes. Every shape is modelled here from code, so a
-- scene needs no tiles from the import and looks the same on each route.
-- One unit is about a metre: +X right, +Y up, +Z away from the camera.
local sin,cos,pi,sqrt=math.sin,math.cos,math.pi,math.sqrt
local floor,min,max=math.floor,math.min,math.max
local W={}
-- Materials in arena.glsl.
local matte,leaf,bark,stone,blade=0,1,2,3,6

local function hash(a,b)
    local n=sin(a*127.1+(b or 0)*311.7)*43758.5453
    return n-floor(n)
end
W.hash=hash
local function mix(a,b,t) return a+(b-a)*t end
-- Read a colour ramp of {at,r,g,b} stops.
local function ramp(stops,t)
    for i=2,#stops do
        local a,b=stops[i-1],stops[i]
        if t<=b[1] or i==#stops then
            local u=max(0,min(1,(t-a[1])/(b[1]-a[1])))
            return mix(a[2],b[2],u),mix(a[3],b[3],u),mix(a[4],b[4],u)
        end
    end
end

local Shape={}
Shape.__index=Shape
local function new() return setmetatable({vertices={},indices={}},Shape) end
-- The fourteen numbers of a vertex follow W.format.
function Shape:vertex(x,y,z,kind,r,g,b,sway,u,v)
    -- Sky and water move even on a model with no wind, such as a basin.
    if kind==5 or kind==7 then self.animated=true end
    local n=#self.vertices+1
    self.vertices[n]={x,y,z,0,0,0,kind,r,g,b,sway or 0,u or 0,v or 0}
    return n
end
function Shape:tri(a,b,c)
    local t=self.indices
    t[#t+1],t[#t+2],t[#t+3]=a,b,c
end
W.new=new
function Shape:quad(a,b,c,d) self:tri(a,b,c);self:tri(a,c,d) end
-- Average the normals of the faces around each vertex from one index on.
function Shape:smooth(first)
    local p,t=self.vertices,self.indices
    for i=first or 1,#t,3 do
        local a,b,c=p[t[i]],p[t[i+1]],p[t[i+2]]
        local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        local x,y,z=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
        for _,q in ipairs({a,b,c}) do q[4],q[5],q[6]=q[4]+x,q[5]+y,q[6]+z end
    end
    for _,q in ipairs(p) do
        local l=sqrt(q[4]^2+q[5]^2+q[6]^2)
        if l>1e-9 then q[4],q[5],q[6]=q[4]/l,q[5]/l,q[6]/l end
    end
    return self
end

W.format={{"VertexPosition","float",3},{"Surface","float",4},{"Pigment","float",4},{"VertexTexCoord","float",2}}

-- A closed tube through {x,y,z,radius} rings. Its V coordinate follows the
-- length in metres and U the girth, so bark keeps square pixels.
local function tube(s,rings,sides,kind,tint,rough)
    local prev
    local run=0
    for i,q in ipairs(rings) do
        if i>1 then
            local p=rings[i-1]
            run=run+sqrt((q[1]-p[1])^2+(q[2]-p[2])^2+(q[3]-p[3])^2)
        end
        local a,b=rings[max(1,i-1)],rings[min(#rings,i+1)]
        local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local l=sqrt(dx*dx+dy*dy+dz*dz)
        dx,dy,dz=dx/l,dy/l,dz/l
        -- Any frame across the axis will do, as long as neighbours agree.
        local hx,hy,hz=0,0,1
        if math.abs(dz)>.9 then hx,hy,hz=1,0,0 end
        local ux,uy,uz=hy*dz-hz*dy,hz*dx-hx*dz,hx*dy-hy*dx
        l=sqrt(ux*ux+uy*uy+uz*uz)
        ux,uy,uz=ux/l,uy/l,uz/l
        local vx,vy,vz=dy*uz-dz*uy,dz*ux-dx*uz,dx*uy-dy*ux
        local loop={}
        for j=0,sides do
            local t=j%sides/sides*2*pi
            local r=q[4]*(1+(rough or 0)*(hash(j%sides,i)-.5))
            local c,d=cos(t)*r,sin(t)*r
            local lr,lg,lb=tint(i,j%sides)
            loop[j]=s:vertex(q[1]+ux*c+vx*d,q[2]+uy*c+vy*d,q[3]+uz*c+vz*d,kind,lr,lg,lb,0,
                j/sides*2*pi*q[4],run)
        end
        if prev then
            for j=0,sides-1 do s:quad(prev[j],prev[j+1],loop[j+1],loop[j]) end
        end
        prev=loop
    end
    return prev
end

-- Firs carry stacked skirts of boughs. Each skirt hangs steeply, flares at
-- the rim and ends in separate points, dark beneath the skirt above it and
-- sunlit at the tips.
local boughs={{0,.13,.215,.215},{.34,.185,.30,.275},{.64,.27,.41,.315},{.87,.42,.55,.35},{1,.58,.70,.43}}
local steps={0,.30,.58,.82,1}
function W.fir(seed,spread,tiers)
    local s=new()
    local function rnd(a,b) return hash(a*7.31+seed*17.7,(b or 0)+seed*3.1) end
    local lean=(rnd(1)-.5)*.03
    local trunk={}
    for i,q in ipairs({{0,.062},{.018,.047},{.06,.040},{.22,.036},{.55,.022},{.9,.006}}) do
        trunk[i]={lean*q[1],q[1],0,q[2]}
    end
    tube(s,trunk,9,bark,function(i) local d=i<3 and .84 or 1;return .47*d,.29*d,.26*d end,.12)
    for i=0,tiers-1 do
        local up=i/(tiers-1)
        local low=.185+.65*up^.94
        local R=spread*((1-up)^.82*.93+.13)*(.93+.14*rnd(i,40))
        local top=min(1,low+.31-.115*up)
        local neck=i==tiers-1 and .001 or R*.13
        local points=floor(17-7*up+.5)
        local n=points*2
        local turn=rnd(i,41)*2*pi
        local loops={}
        for k,t in ipairs(steps) do
            local loop={}
            for j=0,n-1 do
                local a=turn+j/n*2*pi
                local tip=j%2==0
                local wild=rnd(i*31+floor(j/2),42)
                local r=neck+(R-neck)*(.42*t+.58*t^2.3)
                local y=mix(top,low,t^.92)
                if tip then
                    r=r*(1+(.16*wild-.02)*t^3)
                    y=y-(.008+.036*wild)*t^4*(1.15-.6*up)
                else
                    r=r*(1-.125*t)
                    y=y+.026*t^4*(1.1-.5*up)
                end
                local cr,cg,cb=ramp(boughs,t-.09*(1-wild)*t+(tip and .03 or -.10)*t)
                local tone=.93+.14*rnd(i*13+j,43)
                loop[j]=s:vertex(lean*y+r*sin(a),y,r*cos(a),leaf,cr*tone,cg*tone,cb*tone,
                    y*.55+t*.16,a*R*3.2,t*.9)
            end
            if k>1 then
                local p=loops[k-1]
                for j=0,n-1 do
                    local q=(j+1)%n
                    s:quad(p[j],loop[j],loop[q],p[q])
                end
            end
            loops[k]=loop
        end
        -- Close the skirt from below. The camera is lower than most rims.
        local rim=loops[#loops]
        local hub=s:vertex(lean*low,low+.06,0,leaf,.07,.125,.14,low*.5,0,0)
        for j=0,n-1 do
            local q,p=(j+1)%n,s.vertices
            local a,b=p[rim[j]],p[rim[q]]
            local va=s:vertex(a[1]*.985,a[2]+.001,a[3]*.985,leaf,.115,.20,.18,a[11],0,0)
            local vb=s:vertex(b[1]*.985,b[2]+.001,b[3]*.985,leaf,.115,.20,.18,b[11],0,0)
            s:tri(hub,vb,va)
        end
    end
    return s:smooth()
end

-- Scatter folded leaves over a dark core. The ball is given by its centre and
-- radii; colours run from the ramp's dark foot to its sunlit crown.
local foliage={{0,.13,.235,.145},{.4,.245,.40,.175},{.75,.40,.565,.215},{1,.585,.71,.285}}
local function clump(s,seed,count,size,ball,stops)
    local X,Y,Z,rx,ry=unpack(ball)
    local ground=ball.ground
    local function rnd(a,b) return hash(a*3.77+seed*11.3,(b or 0)+seed) end
    local function normal(n,x,y,z)
        local q,l=s.vertices[n],sqrt(x*x+y*y+z*z)
        q[4],q[5],q[6]=x/l,y/l,z/l
    end
    local rings={}
    local dark=stops[1]
    for i=0,6 do
        local loop={}
        local e=(ground and i/6*1.06-.06 or i/3-1)*pi/2
        for j=0,9 do
            local a=j*pi/5
            local r=cos(e)*.84*(1+.10*sin(3*a+seed))
            local y=Y+ry*.84*sin(e)
            if ground then y=max(0,y) end
            loop[j]=s:vertex(X+r*sin(a)*rx,y,Z+r*cos(a)*rx,leaf,dark[2]*.95,dark[3]*.95,dark[4]*.95,.1,0,0)
            normal(loop[j],cos(e)*sin(a),sin(e)+.01,cos(e)*cos(a))
        end
        if i>0 then
            for j=0,9 do s:quad(rings[i-1][j],rings[i-1][(j+1)%10],loop[(j+1)%10],loop[j]) end
        end
        rings[i]=loop
    end
    for i=1,count do
        local a=i*2.39996+(rnd(i,1)-.5)*.5
        local e=(i-.5)/count
        e=math.asin(ground and min(1,e*1.08-.08) or e*2-1)
        local bulge=1+.13*sin(3*a+seed)+.09*sin(5*a+6.3*e+seed*2)
        local dx,dy,dz=cos(e)*sin(a),sin(e),cos(e)*cos(a)
        local x,y,z=X+dx*rx*bulge,Y+ry*dy*bulge,Z+dz*rx*bulge
        local l=size*(.75+.5*rnd(i,2))
        -- Tip outwards and up, with the blade turned at random about the stem.
        local tx,ty,tz=dx*.75+(rnd(i,3)-.5)*.9,dy*.55+.50,dz*.75+(rnd(i,4)-.5)*.9
        local k=l/sqrt(tx*tx+ty*ty+tz*tz)
        tx,ty,tz=tx*k,ty*k,tz*k
        local bx,by,bz=ty*dz-tz*dy,tz*dx-tx*dz,tx*dy-ty*dx
        k=l*.36/max(1e-6,sqrt(bx*bx+by*by+bz*bz))
        bx,by,bz=bx*k,by*k,bz*k
        local r,g,b=ramp(stops,(y-Y+(ground and .1 or ry))/(ry*(ground and 1.12 or 2))+(rnd(i,5)-.5)*.42)
        local function point(along,side,light)
            local py=y+ty*along+by*side-.10*l*along*along
            if ground then py=max(.005,py) end
            local n=s:vertex(x+tx*along+bx*side,py,z+tz*along+bz*side,leaf,r*light,g*light,b*light,.12+(y-Y)*.3,i,along)
            normal(n,dx*.8,dy*.7+.45,dz*.8)
            return n
        end
        local root,left,right,tip=point(-.2,0,.72),point(.42,-1,.93),point(.42,1,1.05),point(1,0,1.16)
        s:tri(root,right,tip)
        s:tri(root,tip,left)
    end
end
function W.shrub(seed,count,size)
    local s=new()
    clump(s,seed,count,size,{0,.10,0,.5,.66,ground=true},foliage)
    return s
end

-- A round tree: a forked trunk under a few overlapping balls of leaves.
local canopy={{0,.125,.235,.165},{.38,.23,.385,.185},{.72,.39,.545,.225},{1,.60,.71,.315}}
function W.oak(seed,count)
    local s=new()
    local function rnd(a) return hash(a*4.9+seed*13.1,seed) end
    local function brown(i) local d=i<3 and .86 or 1;return .45*d,.315*d,.245*d end
    tube(s,{{0,0,0,.085},{.004,.03,0,.060},{.012,.12,.004,.046},{0,.30,0,.042},{-.01,.52,0,.034}},9,bark,brown,.12)
    for i=1,3 do
        local a=i*2.1+rnd(i)
        tube(s,{{0,.25,0,.026},{sin(a)*.09,.36,cos(a)*.09,.020},{sin(a)*.17,.50,cos(a)*.15,.011}},6,bark,brown,.1)
    end
    s:smooth()
    local balls={{0,.72,0,.255,.25},{-.19,.56,.03,.19,.16},{.20,.58,-.02,.185,.165},{.03,.55,-.17,.19,.15},{.02,.53,.16,.17,.14}}
    for i,ball in ipairs(balls) do
        ball[1],ball[2]=ball[1]+(rnd(i+5)-.5)*.05,ball[2]+(rnd(i+9)-.5)*.05
        clump(s,seed+i,floor(count*(i==1 and 1.5 or .85)),.066,ball,canopy)
    end
    return s
end

-- Blades leave one crown and bend outwards under their own weight.
local grasses={{0,.16,.29,.13},{.5,.31,.49,.17},{1,.60,.755,.27}}
local reeds={{0,.07,.19,.14},{.45,.15,.39,.20},{1,.44,.70,.31}}
-- One blade of grass, h high, that leaves its root and bends by lean.
local function sprout(s,i,root,a,h,w,lean,sag,tone,colors)
    local x,z=sin(a),cos(a)
    local left,right
    for k=0,3 do
        local t=k/3
        local d=.05+lean*t*t
        local y=h*(t-.18*t*t*sag)
        local r,g,b=ramp(colors,t)
        local wide=w*(1-t)^.7*(k==0 and .7 or 1)
        local function edge(side)
            local n=s:vertex(root[1]+x*d+z*wide*side,y,root[2]+z*d-x*wide*side,blade,r*tone,g*tone,b*tone,y*.9,i,t)
            local q=s.vertices[n]
            q[4],q[5],q[6]=x*.35,.88,z*.35
            return n
        end
        if k==3 then
            s:tri(left,right,(edge(0)))
        else
            local l,r1=edge(-1),edge(1)
            if left then s:quad(left,right,r1,l) end
            left,right=l,r1
        end
    end
end
function W.tuft(seed,count,height,flare)
    local s=new()
    local function rnd(a,b) return hash(a*5.13+seed*7.9,(b or 0)+seed) end
    for i=1,count do
        local lean=flare*(.25+.75*rnd(i,1))
        local h=height*(.62+.38*rnd(i,2))*(1.12-.35*rnd(i,1))
        sprout(s,i,{0,0},i*2.39996+rnd(i)*.8,h,.030+.016*rnd(i,3),lean,lean/flare,.86+.28*rnd(i,4),grasses)
    end
    return s
end
-- A stretch of tall grass, two metres wide and knee high.
function W.thicket(seed)
    local s=new()
    local function rnd(a,b) return hash(a*3.71+seed*9.3,(b or 0)+seed) end
    for i=1,120 do
        local x,z=(i-.5)/30-1,rnd(i,5)*.8-.4
        if i>60 then x=x-2 end
        local bend=.3+.7*rnd(i,1)
        sprout(s,i,{x,z},rnd(i,2)*6.2832,(.50+.26*rnd(i,3))*(1-.25*math.abs(x)^4),.030+.022*rnd(i,4),.20*bend,bend,
            .80+.34*rnd(i,6),reeds)
    end
    return s
end

-- Cut a sphere with a few planes for a boulder with worn, flat faces.
local function sphere(levels)
    local p={{0,1,0},{0,-1,0}}
    for i=0,3 do p[#p+1]={sin(i*pi/2),0,cos(i*pi/2)} end
    local t={}
    for i=0,3 do
        local a,b=3+i,3+(i+1)%4
        t[#t+1]={1,a,b}
        t[#t+1]={2,b,a}
    end
    for _=1,levels do
        local mids,next={},{}
        local function mid(a,b)
            local key=min(a,b)*65536+max(a,b)
            if not mids[key] then
                local q,r=p[a],p[b]
                local x,y,z=q[1]+r[1],q[2]+r[2],q[3]+r[3]
                local l=sqrt(x*x+y*y+z*z)
                p[#p+1]={x/l,y/l,z/l}
                mids[key]=#p
            end
            return mids[key]
        end
        for _,q in ipairs(t) do
            local a,b,c=unpack(q)
            local d,e,f=mid(a,b),mid(b,c),mid(c,a)
            for _,r in ipairs({{a,d,f},{d,b,e},{f,e,c},{d,e,f}}) do next[#next+1]=r end
        end
        t=next
    end
    return p,t
end
function W.boulder(seed,levels,flat)
    local s=new()
    local function rnd(a,b) return hash(a*9.17+seed*5.3,(b or 0)+seed*1.7) end
    local planes={}
    for i=1,15 do
        local a,e=i*2.39996+rnd(i)*1.2,(rnd(i,1)-.22)*1.5
        planes[i]={cos(e)*sin(a),sin(e),cos(e)*cos(a),.62+.27*rnd(i,2)}
    end
    planes[16]={.10*(rnd(1,3)-.5),1,.2*(rnd(2,3)-.5),.60+.12*rnd(3,3)}
    local p,t=sphere(levels)
    for _,q in ipairs(p) do
        local x,y,z=q[1],q[2],q[3]
        local bump=1+.05*sin(5*x+seed)*sin(4*z+seed*2)+.03*sin(11*y+7*x)
        x,y,z=x*bump,y*bump,z*bump
        for _,c in ipairs(planes) do
            local d=x*c[1]+y*c[2]+z*c[3]-c[4]
            if d>0 then x,y,z=x-c[1]*d*.94,y-c[2]*d*.94,z-c[3]*d*.94 end
        end
        y=max(-.16,y)
        local h=(y+.16)/.86
        local grain=.5+.5*sin(6.3*x+3.1*seed)*sin(5.2*z+4.4*y+seed)
        local shade=.62+.38*min(1,h*1.7)
        s:vertex(x*.5,h*.86*flat,z*.5,stone,mix(.44,.55,grain)*shade,mix(.45,.51,grain)*shade,
            mix(.51,.55,grain)*shade,0,x+seed*3,z+y)
    end
    for _,q in ipairs(t) do s:tri(q[1],q[2],q[3]) end
    return s:smooth()
end

-- A fallen trunk along X, broken at both ends.
function W.log()
    local s=new()
    local rings={}
    for i=0,10 do
        local t=i/10
        rings[i+1]={(t-.5)*2,.225+.035*sin(t*4.2),.07*sin(t*3.1),.205+.03*sin(t*7+1)-.035*t}
    end
    local function brown(i,j)
        local d=.80+.32*hash(j,3)+.10*hash(i,j)
        return .50*d,.315*d,.265*d
    end
    local last=tube(s,rings,14,bark,brown,.16)
    local function cap(first,q,dir)
        local loops
        for k,r in ipairs({{1,.40,.25,.20},{.86,.70,.50,.37},{.62,.60,.41,.30},{.40,.72,.52,.38},{.16,.56,.37,.27}}) do
            local loop={}
            for j=0,13 do
                local e=s.vertices[first+j]
                local x=q[1]+(e[1]-q[1])*r[1]-dir*.05*(1-r[1])
                loop[j]=s:vertex(x,q[2]+(e[2]-q[2])*r[1],q[3]+(e[3]-q[3])*r[1],matte,r[2],r[3],r[4],0,0,0)
            end
            if k>1 then
                for j=0,13 do
                    local a,b,c,d=loops[j],loops[(j+1)%14],loop[(j+1)%14],loop[j]
                    if dir>0 then s:quad(a,b,c,d) else s:quad(d,c,b,a) end
                end
            end
            loops=loop
        end
        local hub=s:vertex(q[1]-dir*.05,q[2],q[3],matte,.42,.27,.2,0,0,0)
        for j=0,13 do
            if dir>0 then s:tri(loops[j],loops[(j+1)%14],hub) else s:tri(hub,loops[(j+1)%14],loops[j]) end
        end
    end
    cap(last[0],rings[11],1)
    cap(1,rings[1],-1)
    tube(s,{{.18,.30,-.05,.085},{.25,.47,-.11,.07},{.29,.58,-.15,.05},{.295,.585,-.152,.001}},8,bark,brown,.1)
    return s:smooth()
end

local function lathe(s,x,z,profile,sides,kind,tint)
    local prev
    for k,q in ipairs(profile) do
        local loop={}
        for j=0,sides-1 do
            local a=j/sides*2*pi
            local r,g,b=tint(q,k)
            loop[j]=s:vertex(x+q[1]*sin(a),q[2],z+q[1]*cos(a),kind,r,g,b,0,0,0)
        end
        if prev then
            for j=0,sides-1 do s:quad(prev[j],prev[(j+1)%sides],loop[(j+1)%sides],loop[j]) end
        end
        prev=loop
    end
end
function W.mushrooms()
    local s=new()
    for _,m in ipairs({{0,0,1},{.17,.09,.72},{-.15,.07,.58},{.05,.20,.46}}) do
        local k=m[3]
        lathe(s,m[1],m[2],{{.035*k,0},{.030*k,.13*k}},7,matte,function() return .86,.79,.66 end)
        lathe(s,m[1],m[2],{{.03*k,.115*k},{.125*k,.10*k},{.13*k,.125*k},{.10*k,.185*k},{.05*k,.215*k},{.001,.222*k}},
            10,matte,function(q)
                local t=q[2]/k
                if t<.11 then return .80,.55,.36 end
                return .93,mix(.36,.55,(t-.12)*9),.16
            end)
    end
    return s:smooth()
end
function W.blossoms(seed)
    local s=W.tuft(seed,9,.20,.16)
    for i=1,4 do
        local a=i*1.7+seed
        local d=.05+.09*hash(i,seed)
        local x,y,z=sin(a)*d,.17+.09*hash(i,seed+2),cos(a)*d
        local hub=s:vertex(x,y+.012,z,matte,.97,.80,.30,.2,0,0)
        local ring={}
        for j=0,9 do
            local b=j*pi/5
            local r=j%2==0 and .048 or .022
            ring[j]=s:vertex(x+r*sin(b),y+(j%2==0 and .012 or 0),z+r*cos(b)-.0,matte,.95,.95,1,.2,0,0)
        end
        for j=0,9 do s:tri(hub,ring[j],ring[(j+1)%10]) end
        for j=0,9 do local q=s.vertices[ring[j]];q[4],q[5],q[6]=0,.9,-.4 end
        local q=s.vertices[hub]
        q[4],q[5],q[6]=0,.9,-.4
    end
    return s
end

function Shape:box(x,y,z,X,Y,Z,r,g,b,kind,sides)
    kind=kind or matte
    local function face(p,q,m,n,light)
        local id={}
        for i,c in ipairs({p,q,m,n}) do
            id[i]=self:vertex(c[1],c[2],c[3],kind,r*light,g*light,b*light,0,c[1]+c[3],c[2])
        end
        self:quad(id[1],id[2],id[3],id[4])
    end
    -- Wound so that every face looks outwards, nearest side first.
    face({x,y,z},{x,Y,z},{X,Y,z},{X,y,z},1)
    if sides==false then return end
    face({X,y,z},{X,Y,z},{X,Y,Z},{X,y,Z},.94)
    face({x,y,Z},{x,Y,Z},{x,Y,z},{x,y,z},.94)
    face({x,Y,z},{x,Y,Z},{X,Y,Z},{X,Y,z},1.06)
    face({X,y,Z},{X,Y,Z},{x,Y,Z},{x,y,Z},.9)
    face({x,y,Z},{x,y,z},{X,y,z},{X,y,Z},.8)
end

-- One length of a rail fence, along X.
function W.fence()
    local s=new()
    for i=0,2 do
        local x=i*.9
        tube(s,{{x,0,0,.062},{x+.01,.40,0,.058},{x,.86,0,.055},{x,.90,0,.028}},7,bark,function() return .60,.45,.32 end,.14)
    end
    for k,y in ipairs({.36,.67}) do
        tube(s,{{-.12,y+.01,-.05,.036},{.9,y-.015*k,-.055,.040},{1.92,y+.012,-.05,.036}},6,bark,
            function() return .66,.51,.36 end,.10)
    end
    return s:smooth()
end
function W.sign()
    local s=new()
    tube(s,{{0,0,.03,.045},{0,.95,.03,.042}},7,bark,function() return .52,.38,.27 end,.1)
    s:box(-.42,.52,-.05,.42,1.02,.0,.64,.48,.32,bark)
    s:box(-.36,.57,-.065,.36,.97,-.049,.80,.67,.47)
    for i,w in ipairs({.50,.58,.36}) do s:box(-.29,.90-i*.09,-.072,-.29+w,.925-i*.09,-.064,.42,.31,.24) end
    return s:smooth()
end

-- Rolling country on the skyline, as one soft strip of hills.
function W.hills(seed,width,height,low,high)
    local s=new()
    local prev
    for i=0,60 do
        local x=(i/60-.5)*width
        local y=height*(.42+.26*sin(i*.21+seed)+.17*sin(i*.47+seed*2.3)+.10*sin(i*.93+seed))
        local a=s:vertex(x,-.4,-3.2,matte,low[1],low[2],low[3])
        local b=s:vertex(x,y*.62,-1.5,matte,(low[1]+high[1])/2,(low[2]+high[2])/2,(low[3]+high[3])/2)
        local c=s:vertex(x,y,0,matte,high[1],high[2],high[3])
        if prev then s:quad(prev[1],prev[2],b,a);s:quad(prev[2],prev[3],c,b) end
        prev={a,b,c}
    end
    return s:smooth()
end

-- Peaks: a jagged cone with snow or bare rock at the summit.
function W.peak(seed,cap)
    local s=new()
    local prev
    local rock,shade={.50,.46,.47},{.36,.35,.40}
    for k=0,7 do
        local t=k/7
        local loop={}
        for j=0,17 do
            local a=j/18*2*pi
            local r=.62*(1-t)^1.12*(1+.30*(hash(floor(j/2),seed)-.5)+.16*(hash(j,seed+k)-.5))
            local white=cap and t>.62+.16*(hash(j,seed+3)-.5)
            local m=hash(j*3+k,seed)
            local c=white and {.93,.95,1} or {mix(shade[1],rock[1],m),mix(shade[2],rock[2],m),mix(shade[3],rock[3],m)}
            loop[j]=s:vertex(sin(a)*r,t+.05*(hash(j,k+seed)-.5)*(1-t),cos(a)*r,matte,c[1],c[2],c[3])
        end
        if prev then for j=0,17 do s:quad(prev[j],prev[(j+1)%18],loop[(j+1)%18],loop[j]) end end
        prev=loop
    end
    return s:smooth()
end

-- A peak without its tip. Lava glows in the crater and runs down one side.
function W.volcano(seed)
    local s=new()
    local prev
    for k=0,8 do
        local t=k/8
        local loop={}
        for j=0,23 do
            local a=j/24*2*pi
            local r=(.62*(1-t)^1.25+.085)*(1+.20*(hash(floor(j/2),seed)-.5)+.12*(hash(j,seed+k)-.5))
            local run=(j%24==11 or j%24==13 and k>3) and k>1
            local hot=k==8 or run
            local m=hash(j*3+k,seed)
            local c=hot and {1,.50-.12*(1-t),.16} or {mix(.21,.33,m),mix(.17,.25,m),mix(.18,.23,m)}
            loop[j]=s:vertex(sin(a)*r,t*.62+.02*(hash(j,k+seed)-.5),cos(a)*r,hot and 8 or matte,c[1],c[2],c[3])
        end
        if prev then
            for j=0,23 do
                local n=(j+1)%24
                local i1,i2,i3,i4=prev[j],prev[n],loop[n],loop[j]
                local v1,v2,v3,v4=s.vertices[i1],s.vertices[i2],s.vertices[i3],s.vertices[i4]
                if v1[7]~=v2[7] or v2[7]~=v3[7] or v3[7]~=v4[7] then
                    local mat=(v1[7]==8 and v4[7]==8) and 8 or matte
                    local function pick(idx)
                        local v=s.vertices[idx]
                        if v[7]==mat then return idx end
                        return s:vertex(v[1],v[2],v[3],mat,v[8],v[9],v[10],v[11],v[12],v[13])
                    end
                    i1,i2,i3,i4=pick(i1),pick(i2),pick(i3),pick(i4)
                end
                s:quad(i1,i2,i3,i4)
            end
        end
        prev=loop
    end
    return s:smooth()
end
-- A pool of lava, flat on the ground, with a dark crust around it.
function W.magma(seed)
    local s=new()
    -- Keep lava (8) and crust (0) vertices separate so kind never blends across water (7).
    s.animated=true
    local middle=s:vertex(0,.022,0,8,1,.80,.36)
    local rings={}
    for k,q in ipairs({{.55,.022,8,1,.56,.18},{.80,.020,8,.90,.30,.10},{.80,.020,matte,.22,.14,.13},{1,.012,matte,.16,.11,.11}}) do
        rings[k]={}
        for j=0,17 do
            local a=j/18*2*pi
            local r=q[1]*(1+.34*(hash(j,seed)-.5)+.12*sin(a*3+seed))
            rings[k][j]=s:vertex(sin(a)*r,q[2],cos(a)*r*.62,q[3],q[4],q[5],q[6])
        end
    end
    for j=0,17 do
        local n=(j+1)%18
        s:tri(middle,rings[1][j],rings[1][n])
        s:quad(rings[1][j],rings[2][j],rings[2][n],rings[1][n])
        s:quad(rings[3][j],rings[4][j],rings[4][n],rings[3][n])
    end
    return s:smooth()
end
-- Columns of cave rock. A negative height hangs from the roof.
function W.spire(seed)
    local s=new()
    local prev
    for k=0,9 do
        local t=k/9
        local loop={}
        for j=0,12 do
            local a=j%13/13*2*pi
            local r=.20*((1-t)^1.35+.02)*(1+.32*(hash(j,seed)-.5)+.18*(hash(j,k+seed)-.5))*(1+.12*sin(t*21+seed))
            local d=.72+.42*t
            loop[j]=s:vertex(sin(a)*r+.03*sin(t*5+seed)*t,t,cos(a)*r,stone,.50*d,.44*d,.43*d,0,j,t)
        end
        if prev then for j=0,12 do s:quad(prev[j],prev[(j+1)%13],loop[(j+1)%13],loop[j]) end end
        prev=loop
    end
    return s:smooth()
end
-- Clusters of six-sided crystal.
function W.crystals(seed,tint)
    local s=new()
    for i=1,6 do
        local a=i*1.9+seed
        local lean=(i==1 and .05 or .22+.16*hash(i,seed))
        local h=(i==1 and 1 or .42+.38*hash(i,seed+1))
        local w=.085+.05*hash(i,seed+2)
        local bx,bz=sin(a)*(i==1 and 0 or .14),cos(a)*(i==1 and 0 or .14)
        local prev
        for _,q in ipairs({{0,1},{.74,.86},{1,.02}}) do
            local loop={}
            for j=0,5 do
                local b=j*pi/3+i
                local d=(.55+.75*q[1])*(.80+.40*hash(j,i+seed))
                loop[j]=s:vertex(bx+sin(a)*lean*q[1]*h+sin(b)*w*q[2],h*q[1],bz+cos(a)*lean*q[1]*h+cos(b)*w*q[2],
                    8,tint[1]*d,tint[2]*d,tint[3]*d)
            end
            if prev then for j=0,5 do s:quad(prev[j],prev[(j+1)%6],loop[(j+1)%6],loop[j]) end end
            prev=loop
        end
    end
    return s:smooth()
end

function W.palm(seed)
    local s=new()
    local bend=.16+.10*hash(seed,1)
    local rings={}
    for i=0,9 do
        local t=i/9
        rings[i+1]={bend*t*t,t*.80,0,.034*(1-.42*t)+(i==0 and .016 or 0)+.004*(i%2)}
    end
    tube(s,rings,8,bark,function(i) local d=i%2==0 and .82 or 1;return .62*d,.49*d,.35*d end,.05)
    s:smooth()
    for i=1,11 do
        local a=i*2.39996
        local rise=.55-.95*(i/11)
        local prev
        for k=0,6 do
            local t=k/6
            local r=.40*t*(1-.10*t)
            local y=.80+rise*.30*t-.34*t*t
            local x,z=bend+sin(a)*r,cos(a)*r
            local w=.058*sin(pi*min(1,.12+t*.88))^.7*(1+.2*(k%2))
            local tone=.80+.32*t
            local cr,cg,cb=.33*tone,.52*tone,.23*tone
            local l=s:vertex(x+cos(a)*w,y-.030-.02*t,z-sin(a)*w,leaf,cr*.86,cg*.86,cb*.9,t*.3+.2,t*3,0)
            local m=s:vertex(x,y,z,leaf,cr*1.16,cg*1.14,cb,t*.3+.2,t*3,.5)
            local o=s:vertex(x-cos(a)*w,y-.030-.02*t,z+sin(a)*w,leaf,cr*.94,cg*.94,cb,t*.3+.2,t*3,1)
            for _,n in ipairs({l,m,o}) do local q=s.vertices[n];q[4],q[5],q[6]=sin(a)*.4,.86,cos(a)*.4 end
            if prev then s:quad(prev[1],prev[2],m,l);s:quad(prev[2],prev[3],o,m) end
            prev={l,m,o}
        end
    end
    local first=#s.indices+1
    for i=1,3 do
        local a=i*2.1
        lathe(s,bend+sin(a)*.03,cos(a)*.03,{{.001,.735},{.022,.75},{.026,.77},{.001,.80}},7,matte,function() return .43,.29,.18 end)
    end
    return s:smooth(first)
end

-- Shallow water with a ragged shore on the near side, then foam and wet sand.
function W.shore(width,depth,tint)
    local s=new()
    local prev
    for i=0,90 do
        local x=(i/90-.5)*width
        local e=.55*sin(x*.42)+.30*sin(x*1.13+1.4)+.16*sin(x*2.9+.6)
        local a=s:vertex(x,.012,e-.62,matte,.66,.57,.40)
        local b=s:vertex(x,.014,e-.10,matte,.60,.52,.38)
        local c=s:vertex(x,.022,e-.12,matte,.93,.97,.97)
        local d=s:vertex(x,.024,e+.10+.06*sin(x*5),matte,.90,.96,.97)
        local f=s:vertex(x,.02,e+.10,7,tint[1]*1.16,tint[2]*1.12,tint[3])
        local g=s:vertex(x,.02,e+3,7,tint[1],tint[2],tint[3])
        local h=s:vertex(x,.02,depth,7,tint[1]*.72,tint[2]*.80,tint[3]*.92)
        for _,n in ipairs({a,b,c,d,f,g,h}) do s.vertices[n][5]=1 end
        if prev then
            for k,q in ipairs({{a,b},{c,d},{f,g},{g,h}}) do
                local p=({{prev[1],prev[2]},{prev[3],prev[4]},{prev[5],prev[6]},{prev[6],prev[7]}})[k]
                s:quad(p[1],p[2],q[2],q[1])
            end
        end
        prev={a,b,c,d,f,g,h}
    end
    return s
end
function W.lilies(seed)
    local s=new()
    for i=1,6 do
        local a=i*2.39996+seed
        local d=.16*sqrt(i)
        local x,z=sin(a)*d,cos(a)*d
        local r=.10+.05*hash(i,seed)
        local hub=s:vertex(x,.035,z,matte,.32,.50,.24)
        local ring={}
        for j=0,10 do
            local b=j/11*5.6+a
            ring[j]=s:vertex(x+sin(b)*r,.04,z+cos(b)*r,matte,.40,.60,.29)
        end
        for j=0,9 do s:tri(hub,ring[j],ring[j+1]) end
        if i%3==1 then
            for j=0,6 do
                local b=j*.9
                local p=s:vertex(x,.05,z,matte,.98,.80,.86)
                local q=s:vertex(x+sin(b)*.055+cos(b)*.02,.10,z+cos(b)*.055-sin(b)*.02,matte,1,.88,.93)
                local t=s:vertex(x+sin(b)*.055-cos(b)*.02,.10,z+cos(b)*.055+sin(b)*.02,matte,1,.88,.93)
                s:tri(p,q,t)
            end
        end
    end
    for _,q in ipairs(s.vertices) do q[4],q[5],q[6]=0,1,0 end
    return s
end
-- A flat stone just above the water, for those who can't swim.
function W.slab(seed)
    local s=new()
    local prev
    for k,q in ipairs({{1.02,-.08},{1.03,.02},{.99,.075},{.93,.10},{.5,.105},{.001,.105}}) do
        local loop={}
        for j=0,31 do
            local a=j*pi/16
            local r=q[1]*(1+.10*sin(a*3+seed)+.05*sin(a*7+seed*2)+(k<5 and .05*(hash(j,seed+(k>2 and 1 or 0))-.5) or 0))
            loop[j]=s:vertex(sin(a)*r,q[2],cos(a)*r,stone,.50,.48,.47)
        end
        if prev then for j=0,31 do s:quad(prev[j],prev[(j+1)%32],loop[(j+1)%32],loop[j]) end end
        prev=loop
    end
    return s:smooth()
end
-- Level ground, for land beyond a lake.
function W.land(width,near,far,r,g,b)
    local s=new()
    local prev
    for i=0,48 do
        local x=(i/48-.5)*width
        local z=near+.35*sin(x*.6)+.2*sin(x*1.7)
        local p,q,o=s:vertex(x,-.1,z-.35,matte,r*.62,g*.60,b*.62),s:vertex(x,.20,z,matte,r,g,b),s:vertex(x,.22,far,matte,r,g,b)
        if prev then s:quad(prev[1],prev[2],q,p);s:quad(prev[2],prev[3],o,q) end
        prev={p,q,o}
    end
    return s:smooth()
end
W.tube,W.lathe=tube,lathe
return W
