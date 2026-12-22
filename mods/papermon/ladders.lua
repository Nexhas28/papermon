-- The collision code identifies the traversable foot of the ladder.
-- Its upper half may be drawn over a cliff, a boulder, or open ground.
-- Remove that overprint before any wall outlines are computed.
local _,module=...
local Art,P=module("art"),module("parts")
local L={}

local function match(ts,a,b)
    if not a or not b then return 0 end
    local n=0
    for j=0,15 do
        for _,i in ipairs({0,1,14,15}) do
            if Art.pixel(ts,a,i,j)==Art.pixel(ts,b,i,j) then n=n+1 end
        end
    end
    return n
end

function L.plan(g,x,z,c,trimmed)
    -- In the shared cave bank the two hatch designs are one cell tall.
    -- Every other ladder has a separate upper stamp on a blocked cell.
    if c.beh~=0x61 or c.coll~=0x72 then return end
    local top=g:at(x,z-1)
    if c.mid==0x285 or c.mid==0x2af then
        c.shaft=true
    elseif not top or top.void or top.coll~=7 then
        return
    else
        local ts=g.sources[c.pair]
        local t=Art.tile(ts,top.mid)
        if match(ts,t,Art.tile(ts,0x299))>=32 then
            -- The 3D rails replace the painted ones. Keep just the
            -- matched rock face behind them when folding the bank.
            top.crag,top.joinStamp=true,0x299
        else
            -- The upper stamp is an overprint. It cannot also seed a
            -- rock band or contribute a height to a neighbouring tile.
            top.cliff,top.crag,top.rockScale,top.rockTop,top.rockFace=nil,nil,nil,nil,nil
            local plain=match(ts,t,Art.tile(ts,0x283))
            local edge=trimmed and match(ts,t,Art.tile(ts,trimmed)) or 0
            if math.max(plain,edge)>=25 then
                top.stone=true
                top.rockSkin=0x283
                -- Recover the floor from the intact stone without ladder ink.
                if edge>plain then top.overprint=trimmed end
            else
                top.entry=true
            end
        end
    end
    -- A border that runs on both sides also runs behind the rungs.
    local l,r=g:at(x-1,z),g:at(x+1,z)
    if l and r and l.mid==r.mid and l.coll~=7 and r.coll~=7 then c.soil=l.mid end
    c.ladder=true
end

-- Original wood, mineral and metal palettes vary between the caves.
-- Read the post, highlight and outline directly from the ladder foot.
local function palette(g,c)
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    local function tex(x,y)
        local k=Art.pixel(ts,t,x,y)
        if k and k>0 then return k end
    end
    local mid,glint,line
    if c.shaft then
        mid,glint,line=tex(5,5),tex(12,10),tex(4,4)
        if mid==glint then glint=tex(5,0) or mid end
        if line==glint or line==mid then line=nil end
    elseif tex(4,1)==tex(4,4) and tex(4,1)==tex(4,8) then
        mid,glint,line=tex(4,1),tex(5,5),tex(3,3)
    else
        mid,glint,line=tex(2,3),tex(3,3),tex(3,0)
    end
    return mid or 0xcbb26e,glint or mid or 0xffe399,line or 0x564853
end

local function ladder(p,shaft,mid,glint,line)
    local a,b=shaft and 4.12 or 3.18,shaft and 11.88 or 12.82
    local y,Y=shaft and -10 or 0,shaft and 6.05 or 30.5
    local z=shaft and 6.25 or 5.57
    local dz=shaft and .12 or .154
    for _,x in ipairs({a,b}) do
        local back=z-(Y-y)*dz
        local l,r=x-.91,x+.91
        -- Four sloping faces follow the rung ends, all the way down
        -- into the shaft. End caps can be seen from above.
        local bl,br=p:pt(l,y,z-.88),p:pt(r,y,z-.88)
        local fl,fr=p:pt(l,y,z+.88),p:pt(r,y,z+.88)
        local bh,bk=p:pt(l,Y,back-.88),p:pt(r,Y,back-.88)
        local fh,fk=p:pt(l,Y,back+.88),p:pt(r,Y,back+.88)
        p.m:solid(bh,bk,fk,fh,glint,1.08,true)
        p.m:solid(fh,fk,fr,fl,mid,1.14,true)
        p.m:solid(fk,bk,br,fr,line,1.09,true)
        p.m:solid(bk,bh,bl,br,line,nil,true)
        p.m:solid(bh,fh,fl,bl,mid,.91,true)
        p.m:solid(bl,fl,fr,br,line,nil,true)
        if not shaft then
            p:case(l-.12,.01,z-1.11,r+.12,1.58,z+1,.24,line,mid)
            p:foot(x,z,3.8,3.1,.65)
        end
    end
    local n=shaft and 3 or 6
    for i=0,n-1 do
        local h=Y-3.08-i*4.68
        local at=z-(h-y)*dz
        p:box(a+.66,h-.66,at-.75,b-.66,h+.67,at+.75,mid,1.08)
        p:box(a+.71,h+.52,at-.78,b-.71,h+.85,at+.74,glint)
        p:box(a+.78,h-.71,at+.69,b-.78,h-.38,at+.80,line)
        for _,x in ipairs({a,b}) do
            p:box(x-.30,h-.21,at+.78,x+.30,h+.25,at+.99,line)
        end
    end
end

-- A square floor patch with a genuine circular hole. The inner faces
-- recede below the surface, and the rim leaves the handrails clear.
local function well(p,u,v,line)
    local m=p.m
    local function point(i,r,h)
        local a=(i%16)*math.pi/8
        local x,z=math.cos(a),math.sin(a)
        if not r then return p:pt(x>0 and 16 or 0,h,z>0 and 16 or 0) end
        return p:pt(8+r*x,h,8+r*z)
    end
    local function floor(a,b,c)
        m:tri(a,b,c,u+a[1]-p.x,v+a[3]-p.z,u+b[1]-p.x,v+b[3]-p.z,u+c[1]-p.x,v+c[3]-p.z,1.09,nil,5)
    end
    -- One uninterrupted edge per side, matching the neighbouring
    -- floor exactly. Splitting just one side of that edge into four
    -- creates T junctions, which can crack when projected on the GPU.
    for i=2,14,4 do
        local a,b=point(i,nil,0),point(i+4,nil,0)
        local d0,d1,d2=point(i,7.47,0),point(i+1,7.47,0),point(i+2,7.47,0)
        local d3,d4=point(i+3,7.47,0),point(i+4,7.47,0)
        floor(a,b,d2)
        floor(a,d2,d1)
        floor(a,d1,d0)
        floor(b,d4,d3)
        floor(b,d3,d2)
    end
    for i=0,15 do
        local j=i+1
        local c,d=point(j,7.47,0),point(i,7.47,0)
        local e,f=point(j,6.51,.64),point(i,6.51,.64)
        local g,h=point(j,6.44,-1.47),point(i,6.44,-1.47)
        local k,l=point(j,6.17,-10.65),point(i,6.17,-10.65)
        m:solid(d,c,e,f,line,i%3==1 and 1.22 or 1.07)
        m:solid(f,e,g,h,line,.73)
        m:solid(h,g,k,l,0x292635,.71)
        m:triangle(p:pt(8,-10.65,8),l,k,0x090916)
    end
end

-- A drop without rungs uses the same open floor and inner wall.
function L.pit(m,g,x,z,c)
    local p=P.at(m,g,x,z)
    local u,v=g:sampleOr(0x281,x,z)
    local ts=g.sources[c.pair]
    local rim=Art.pixel(ts,Art.tile(ts,c.mid),8,1)
    well(p,u,v,rim and rim>0 and rim or 0x564853)
end

function L.draw(m,g,x,z,c,rim,light)
    local p=P.at(m,g,x,z)
    local u,v=g:sampleOr(c.soil or g.geology.floor,x,z)
    local mid,glint,line=palette(g,c)
    if c.shaft then well(p,u,v,line)
    elseif not (c.soil and rim(m,g,x,z,c,u,v)) then m:floor(x,z,1,1,0,u,v,light) end
    ladder(p,c.shaft,mid,glint,line)
end
return L
