-- Fittings that give each gym and each room of the Elite Four its own look.
local _,module=...
local F=module("arenaforms")
local tube,lathe,hash=F.tube,F.lathe,F.hash
local sin,cos,pi,floor=math.sin,math.cos,math.pi,math.floor
local Q={}
local matte,stone,glow=0,3,8
local function plain(c,k) k=k or 1;return function() return c[1]*k,c[2]*k,c[3]*k end end

local function orb(s,x,y,z,size,c)
    local prev
    for i=0,8 do
        local e=(i/8-.5)*pi
        local loop={}
        for j=0,15 do
            local a=j*pi/8
            local u,v,w=cos(e)*sin(a),sin(e),cos(e)*cos(a)
            local d=.80+.32*math.max(0,-.45*u+.7*v-.5*w)
            loop[j]=s:vertex(x+u*size,y+v*size,z+w*size,glow,c[1]*d+.12,c[2]*d+.12,c[3]*d+.12)
        end
        if prev then for j=0,15 do s:quad(prev[j],prev[(j+1)%16],loop[(j+1)%16],loop[j]) end end
        prev=loop
    end
end
-- A flat patch that faces up.
local function patch(s,x,z,X,Z,y,kind,c)
    local a,b=s:vertex(x,y,z,kind,c[1],c[2],c[3]),s:vertex(x,y,Z,kind,c[1],c[2],c[3])
    local d,e=s:vertex(X,y,Z,kind,c[1],c[2],c[3]),s:vertex(X,y,z,kind,c[1],c[2],c[3])
    s:quad(a,b,d,e)
end

-- A wide frame of lit panes: greenhouse glass, paper screens. tone gives the
-- colour of a pane from its height.
function Q.panes(width,low,high,columns,rows,frame,tone,streak)
    local s=F.new()
    s:box(-width/2-.1,low-.1,-.06,width/2+.1,high+.1,0,frame[1]*.8,frame[2]*.8,frame[3]*.8)
    local w,h=width/columns,(high-low)/rows
    for j=0,rows-1 do for i=0,columns-1 do
        local x,y=-width/2+i*w,low+j*h
        local r,g,b=tone(rows>1 and j/(rows-1) or 0,hash(i+j*9,3))
        s:box(x+.04,y+.04,-.08,x+w-.04,y+h-.04,-.06,r,g,b,glow,false)
        if streak and (i+j)%2==0 then
            local id={}
            for n,q in ipairs({{.18,.12},{.52,.90},{.66,.90},{.32,.12}}) do
                id[n]=s:vertex(x+w*q[1],y+h*q[2],-.085,glow,r*.5+.5,g*.5+.5,b*.5+.5)
            end
            s:quad(id[1],id[2],id[3],id[4])
        end
    end end
    return s:smooth()
end

-- A tall window that ends in a point.
function Q.arch(frame,low,high)
    local s=F.new()
    local function shape(w,base,shoulder,tip,z,shade)
        local line={{-w,base}}
        for i=0,6 do local t=i/6;line[#line+1]={-w*cos(t*pi/2)^.8,shoulder+(tip-shoulder)*sin(t*pi/2)} end
        for i=5,0,-1 do local t=i/6;line[#line+1]={w*cos(t*pi/2)^.8,shoulder+(tip-shoulder)*sin(t*pi/2)} end
        line[#line+1]={w,base}
        local id={}
        for i,q in ipairs(line) do
            local kind,r,g,b=shade((q[2]-base)/(tip-base))
            id[i]=s:vertex(q[1],q[2],z,kind,r,g,b)
        end
        for i=2,#line-1 do s:tri(id[1],id[i],id[i+1]) end
    end
    shape(1.02,.95,3.9,5.75,-.05,function() return matte,frame[1],frame[2],frame[3] end)
    shape(.86,1.10,3.9,5.50,-.08,function(t)
        return glow,low[1]+(high[1]-low[1])*t,low[2]+(high[2]-low[2])*t,low[3]+(high[3]-low[3])*t
    end)
    local r,g,b=frame[1]*.9,frame[2]*.9,frame[3]*.9
    s:box(-.04,1.10,-.12,.04,5.50,-.09,r,g,b)
    for _,y in ipairs({2.1,3.1,4.1}) do s:box(-.82,y-.035,-.12,.82,y+.035,-.09,r,g,b) end
    s:box(-1.16,.80,-.28,1.16,.96,0,frame[1]*1.1,frame[2]*1.1,frame[3]*1.1)
    return s:smooth()
end

-- A generator with copper rings and a charged ball on top.
function Q.coil(c)
    local s=F.new()
    s:box(-.62,0,-.62,.62,.34,.62,.30,.31,.36)
    s:box(-.48,.34,-.48,.48,.52,.48,.44,.45,.52)
    local profile={{.20,.52}}
    for i=0,8 do
        local y=.62+i*.22
        for _,q in ipairs({{.20,0},{.32,.02},{.32,.12},{.20,.14}}) do profile[#profile+1]={q[1]*(1-.03*i),y+q[2]} end
    end
    lathe(s,0,0,profile,14,matte,function(q) local d=q[1]>.24 and 1 or .5;return .84*d,.50*d,.28*d end)
    lathe(s,0,0,{{.14,2.5},{.40,2.62},{.40,2.70},{.14,2.80}},14,matte,plain({.70,.72,.78}))
    orb(s,0,3.08,0,.36,c)
    return s:smooth()
end
-- Lightning between two of them, along X.
function Q.bolt(seed,length)
    local s=F.new()
    local count=9
    for pass=0,1 do
        local rings={}
        for i=0,count do
            local ends=i==0 or i==count
            rings[#rings+1]={i/count*length,ends and 0 or (hash(i,seed)-.5)*.62,ends and 0 or (hash(i,seed+2)-.5)*.3,
                pass==0 and .032 or .012}
        end
        tube(s,rings,5,glow,plain(pass==0 and {1,.90,.42} or {1,1,.92}))
    end
    return s:smooth()
end
-- A strip of black and yellow stripes on the floor.
function Q.hazard(length)
    local s=F.new()
    patch(s,-length/2,-.19,length/2,.19,.012,matte,{.13,.13,.15})
    for i=0,floor(length/.5)-1 do
        local x=-length/2+i*.5
        local id={}
        for n,q in ipairs({{0,-.16},{.22,.16},{.47,.16},{.25,-.16}}) do
            id[n]=s:vertex(x+q[1],.016,q[2],matte,.92,.72,.16)
        end
        s:quad(id[1],id[2],id[3],id[4])
    end
    return s:smooth()
end

-- A bowl of fire on a stand.
function Q.torch(c)
    local s=F.new()
    lathe(s,0,0,{{.30,0},{.28,.08},{.07,.16},{.06,1.30},{.12,1.36},{.34,1.56},{.36,1.68},{.30,1.66},{.001,1.58}},12,matte,plain(c))
    -- Each inner flame sits further forward, or the outer one would hide it.
    local r0={1,.42,.10}
    for i,q in ipairs({{.27,.86,1,.46,.12},{.19,.66,1,.72,.24},{.10,.44,1,.95,.66}}) do
        local prev
        for k=0,6 do
            local t=k/6
            local loop={}
            for j=0,9 do
                local a=j*pi/5
                local r=q[1]*(1-t)^.8*(.72+.6*sin(t*pi))*(1+.16*sin(a*3+k*1.3))
                loop[j]=s:vertex(sin(a)*r+.05*sin(t*5),1.60+t*q[2],cos(a)*r-.30*(1-r0[i]),glow,q[3],q[4],q[5])
            end
            if prev then for j=0,9 do s:quad(prev[j],prev[(j+1)%10],loop[(j+1)%10],loop[j]) end end
            prev=loop
        end
    end
    return s:smooth()
end
-- Lava that runs down the wall.
function Q.lavafall(seed)
    local s=F.new()
    local prev
    for k=0,18 do
        local t=k/18
        local w=.62+.30*(hash(k,seed)-.5)+.30*(1-t)^3
        local row={}
        for i=0,6 do
            local u=i/3-1
            local hot=(1-u*u)*(.72+.42*hash(i+k*7,seed+1))
            row[i]=s:vertex(u*w+.10*sin(t*7+seed),t*7.2,-.10-.10*(1-u*u),glow,.52+.55*hot,.10+.62*hot*hot,.06+.20*hot*hot)
        end
        if prev then for i=0,5 do s:quad(prev[i],row[i],row[i+1],prev[i+1]) end end
        prev=row
    end
    return s:smooth()
end

-- Tiles that float on the water of a swimming pool.
function Q.deck(width,depth)
    local s=F.new()
    local x,z=width/2,depth/2
    s:box(-x,-.10,-z,x,.085,z,.62,.70,.76)
    local n,m=floor(width/.46+.5),floor(depth/.46+.5)
    local w,d=width/n,depth/m
    for j=0,m-1 do for i=0,n-1 do
        local rim=i==0 or j==0 or i==n-1 or j==m-1
        local k=.94+.08*hash(i,j)
        local c=rim and {.22*k,.50*k,.72*k} or {.66*k,.72*k,.76*k}
        patch(s,-x+i*w+.015,-z+j*d+.015,-x+(i+1)*w-.015,-z+(j+1)*d-.015,.10,matte,c)
    end end
    return s:smooth()
end
-- Red and white floats between the lanes, away from the camera.
function Q.lane(length)
    local s=F.new()
    for i=0,floor(length/.34)-1 do
        local z=i*.34
        local c=floor(i/3)%2==0 and {.92,.28,.24} or {.95,.95,.93}
        tube(s,{{0,.05,z+.02,.02},{0,.05,z+.05,.085},{0,.05,z+.27,.085},{0,.05,z+.31,.02}},8,matte,plain(c))
    end
    return s:smooth()
end

function Q.lantern(c)
    local s=F.new()
    lathe(s,0,0,{{.10,-.46},{.17,-.44},{.17,-.38}},12,matte,plain({.20,.16,.18}))
    lathe(s,0,0,{{.16,-.38},{.30,-.26},{.36,-.06},{.36,.10},{.30,.28},{.16,.40}},14,glow,function(_,k)
        local d=.84+.10*(k%2)
        return c[1]*d,c[2]*d,c[3]*d
    end)
    lathe(s,0,0,{{.17,.40},{.17,.46},{.04,.50},{.02,.54},{.02,4}},12,matte,plain({.20,.16,.18}))
    return s:smooth()
end

-- A lit pattern of squares in the floor.
function Q.pad(c)
    local s=F.new()
    for i,q in ipairs({{.92,.80},{.62,.52},{.30,0}}) do
        local a,b=q[1],q[2]
        local k=.72+.16*i
        local ink={c[1]*k,c[2]*k,c[3]*k}
        if b==0 then patch(s,-a,-a,a,a,.014,glow,ink) else
            patch(s,-a,-a,a,-b,.014,glow,ink);patch(s,-a,b,a,a,.014,glow,ink)
            patch(s,-a,-b,-b,b,.014,glow,ink);patch(s,b,-b,a,b,.014,glow,ink)
        end
    end
    return s:smooth()
end
function Q.ball(c)
    local s=F.new()
    orb(s,0,0,0,.5,c)
    return s:smooth()
end
-- Points of light on a dark wall.
function Q.stars(seed,width,height)
    local s=F.new()
    for i=1,150 do
        local x,y=(hash(i,seed)-.5)*width,1.3+hash(i,seed+1)*height
        local r=.018+.055*hash(i,seed+2)^4
        local d=.45+.55*hash(i,seed+3)
        local id={}
        for n=0,3 do id[n+1]=s:vertex(x-sin(n*pi/2)*r,y-cos(n*pi/2)*r,0,glow,.96*d,.84*d,d) end
        s:quad(id[1],id[2],id[3],id[4])
    end
    return s:smooth()
end

-- Courses of old sandstone, broken off at the top.
function Q.ruin(seed,width)
    local s=F.new()
    for j=0,8 do
        local x=-width/2-(j%2)*.42
        while x<width/2 do
            local w=.70+.26*hash(floor(x*3)+j*17,seed)
            local a,b=math.max(x,-width/2),math.min(x+w,width/2)
            if b-a>.12 and j<5+4*hash(floor((x+9)/1.3),seed) then
                local d=(.86+.24*hash(j*5+floor(x*4),seed+4))*(1-.055*j)
                local out=.10+.14*hash(j*7+floor(x*4),seed+5)
                s:box(a+.02,j*.62,-out,b-.02,j*.62+.59,.2,.80*d,.68*d,.47*d,stone)
            end
            x=x+w
        end
    end
    return s:smooth()
end

-- A dragon of dark stone on a plinth.
function Q.dragon(c)
    local s=F.new()
    s:box(-.80,0,-.80,.80,.22,.80,.40,.36,.44)
    s:box(-.64,.22,-.64,.64,.94,.64,.50,.46,.54)
    s:box(-.72,.94,-.72,.72,1.06,.72,.72,.58,.32)
    tube(s,{{0,1.04,.34,.10},{0,1.20,.24,.36},{0,1.62,.06,.40},{0,2.04,.04,.30},{0,2.42,.06,.20},{0,2.80,-.06,.16},{0,3.04,-.30,.19},
        {0,3.00,-.58,.17},{0,2.92,-.86,.10},{0,2.90,-.98,.03}},10,matte,plain(c))
    for side=-1,1,2 do
        tube(s,{{side*.09,3.12,-.30,.06},{side*.17,3.34,-.10,.045},{side*.20,3.62,.02,.006}},6,matte,plain({.80,.72,.54}))
        tube(s,{{side*.26,1.62,-.10,.13},{side*.36,1.30,-.34,.12},{side*.34,1.08,-.52,.10}},7,matte,plain(c))
        tube(s,{{side*.20,2.02,.14,.07},{side*.78,3.10,.34,.06},{side*1.50,3.46,.46,.02}},6,matte,plain(c))
        local root={side*.20,1.86,.16}
        local tips={{side*.78,3.08,.34},{side*1.50,3.44,.46},{side*1.42,2.62,.46},{side*1.16,2.44,.40},{side*1.06,1.96,.36},
            {side*.74,1.94,.30},
            {side*.52,1.52,.24}}
        for i=2,#tips do
            local d=.72+.14*(i%2)
            local id={}
            for n,q in ipairs({root,tips[i-1],tips[i]}) do id[n]=s:vertex(q[1],q[2],q[3],matte,.62*d,.22*d,.24*d) end
            local back={}
            for n,q in ipairs({root,tips[i-1],tips[i]}) do back[n]=s:vertex(q[1],q[2],q[3]+.01,matte,.62*d,.22*d,.24*d) end
            s:tri(id[1],id[2],id[3]);s:tri(back[1],back[3],back[2])
        end
    end
    return s:smooth()
end

-- Steps up to a high chair at the end of the hall.
function Q.throne(c,trim)
    local s=F.new()
    for i=0,2 do
        local w,z=3.4-.45*i,-1.7+.48*i
        s:box(-w,i*.22,z,w,(i+1)*.22,.6,.74-.04*i,.71-.04*i,.66-.04*i)
        s:box(-w,(i+1)*.22-.04,z-.02,w,(i+1)*.22+.005,z+.05,trim[1],trim[2],trim[3])
        s:box(-1.0,(i+1)*.22,z-.03,1.0,(i+1)*.22+.02,.6,c[1],c[2],c[3])
        s:box(-1.0,i*.22,z-.035,1.0,(i+1)*.22+.02,z,c[1]*.86,c[2]*.86,c[3]*.86)
    end
    s:box(-.62,.66,-.30,.62,1.16,.34,trim[1],trim[2],trim[3])
    s:box(-.50,1.16,-.32,.50,1.28,.20,c[1],c[2],c[3])
    s:box(-.62,1.16,.16,.62,2.90,.36,trim[1],trim[2],trim[3])
    s:box(-.48,1.30,.12,.48,2.70,.18,c[1],c[2],c[3])
    for side=-1,1,2 do
        s:box(side*.56-.08,1.16,-.30,side*.56+.08,1.56,.20,trim[1]*.92,trim[2]*.92,trim[3]*.92)
        orb(s,side*.56,3.02,.26,.13,trim)
    end
    return s:smooth()
end
return Q
