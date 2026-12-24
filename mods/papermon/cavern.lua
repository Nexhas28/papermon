-- A blocked tile may represent a wall, one loose stone, water or a
-- scripted device. Keep non-rock motifs on their own material. All solid
-- wall runs share the outdoor contour builder's corner and seam rules.
local _,module=...
local Art,C,Water,Shell=module("art"),module("contour"),module("water"),module("shell")
local Ladders=module("ladders")
local Steps=module("steps")
local Rubble=module("rubble")
local Forms=module("caveforms")
local Ruins=module("ruinwalls")
local Plateau=module("plateau")
local Banks=module("banks")
local Cave={}
-- Half of these rims and flanks can be floor.
local trims={0x288,0x289,0x28a,0x290,0x291,0x292,0x298,0x299,0x29a,0x29b,0x29c}

local function ground(g,x,z)
    local c=g:at(x,z)
    return c and not c.void and c.extent and c.extent.n>0
end
local function wall(g,x,z)
    local c=g:at(x,z)
    return c and c.cliff
end
local function loose(ts,id)
    return Rubble.caveSkin(ts,id) or Rubble.loose(ts,id)
end
local function stairEdge(pair,id,side,indoor,ts)
    return Banks.stairEdge(pair,id,side,indoor,ts) or Forms.bandScale(pair,id)
end
-- A standalone obstacle on polished ground leaves all four corners
-- exposed. A pillar or bank continuing into the next tile does not.
local function iceStone(g,x,z,c)
    if c.beh~=0x23 then return false end
    local function matches(n)
        if not n or n.void or n.beh~=c.beh or n.coll~=0 then return end
        local function same(i,j) return g:pixel(c.pair,c.mid,i,j)==g:pixel(n.pair,n.mid,i,j) end
        return not same(8,8) and same(0,0) and same(15,0) and same(0,15) and same(15,15)
    end
    return matches(g:at(x,z-1)) or matches(g:at(x,z+1)) or matches(g:at(x-1,z)) or matches(g:at(x+1,z))
end
-- The roof of a bank can carry a crystal or a few pebbles, and ends in
-- a rear rim. Compare the stamp with the plain caps and that rim so it
-- is not mistaken for an open floor.
local function capArt(ts,id,top)
    if id==top then return true end
    local t=Art.tile(ts,id)
    if not t then return false end
    if t.capArt==nil then t.capArt=Art.matchRock(ts,t,{top,0x2cf,0x289})~=false end
    return t.capArt
end
-- A collision-free region can be a painted cap surrounded by rock.
-- Inspect its connected component in the full source layout. A partial
-- camera patch cannot decide whether the terrain has an entrance.
local function isolated(g,x,z,id,ts)
    local memo=g.capCache
    if not memo then memo={}; g.capCache=memo end
    local first=g.key(x,z)
    if memo[first]~=nil then return memo[first] end
    local l=g.layout
    local q,seen={{x,z}},{[first]=true}
    local closed=true
    local function step(i,j)
        local k=g.key(i,j)
        if seen[k] or i<0 or j<0 or i>=l.width or j>=l.height then return end
        seen[k]=true
        local coll=l:collAt(i,j)
        if coll~=7 and coll~=255 then
            if capArt(ts,l:midAt(i,j),id) then q[#q+1]={i,j}
            else closed=false end
        end
    end
    local n=1
    while n<=#q do
        local a,b=unpack(q[n])
        step(a-1,b); step(a+1,b); step(a,b-1); step(a,b+1)
        n=n+1
    end
    for _,v in ipairs(q) do memo[g.key(v[1],v[2])]=closed end
    return closed
end

local function crest(x,z)
    return 1.12+.071*math.sin(1.71*x+.75*z)+.045*math.cos(3.9*z-.8*x)
end
local function base(m,g,x,z)
    local u,v=g:sample(g.geology.floor)
    m:floor(x,z,1,1,0,u,v,.92)
end
-- A cut through a rock face can meet the exposed side of a passage
-- at a re-entrant corner. Return the floor to the back of the rock on
-- a diagonal apron. Both long edges follow the adjacent cell edges.
local function abut(m,g,x,z)
    if ground(g,x,z-1) then return end
    local left,right=ground(g,x-1,z-1),ground(g,x+1,z-1)
    if left and right or not (left or right) then return end
    local dx=left and -1 or 1
    local side,back=g:at(x+dx,z),g:at(x+dx,z-1)
    if not (side and side.extent and side.extent.n==256 and back.extent.n==256) or side.cliff or back.cliff then return end
    local u,v=g:sample(g.geology.floor)
    if not u then return end
    local a,b={x,0,z},{x+1,0,z}
    local c={left and x or x+1,0,z-1}
    m:tri(c,b,a,u+(left and 0 or 1),v,u+1,v+1,u,v+1,.88,nil,5)
end
local function classify(g)
    local ts=g.sources[g.primary]
    local built=g.primary:find("building",1,true)~=nil
    local island=g.primary=="sevii_outdoor"
    local palette,sky={}
    local top,side=0x291,0x299
    if island then top,side=0x351,0x35c end
    for _,id in ipairs({top,side,island and side or 0x2cf}) do
        local tile=Art.tile(ts,id)
        if tile then
            for j=0,15,2 do for i=0,15,2 do
                local c=Art.pixel(ts,tile,i,j)
                if c>0 then palette[c]=true end
            end end
        end
    end
    local max,count,mid,floors=0,{},0x281,{}
    local s=g.survey or g
    for z=s.z0,s.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if ground(g,x,z) then
                local id=c.mid
                local border=c.extent.n<256 and c.extent.rect and
                    (not ground(g,x,z+1) or not ground(g,x,z-1) or not ground(g,x-1,z) or not ground(g,x+1,z))
                if g.high and c.coll==7 and Plateau.barrier(g,x,z,c) then
                    c.stone=true
                elseif c.steps or c.apron then
                    c.tread=true
                elseif border or c.fringe then
                    c.trim=true
                elseif not built and not island and (c.coll==0x2b or c.coll==0 and (c.beh==0 or c.beh==0x32))
                    and capArt(ts,id,top) and isolated(g,x,z,top,ts) then
                    c.cliff,c.crag=true,true
                    g:stand(x,z,g.bankHeight or crest(x+.5,z+.78))
                elseif c.beh==0x61 and c.coll==0x72 then
                    Ladders.plan(g,x,z,c,Forms.trimmedStone(c.pair,ts))
                    if c.shaft then g.relief=true end
                elseif not built and not island and Forms.plan(g,x,z,c) then
                    if c.rockScale or c.form=="pit" then g.relief=true end
                    if c.form=="sky" and not sky then sky={x=x,z=z,mid=id,pair=c.pair} end
                elseif c.coll==7 and not Water.wet(c.beh) then
                    local skin=not built and not island and Rubble.caveSkin(ts,id)
                    if skin or not built and not island and iceStone(g,x,z,c) then
                        c.stone=true
                        if id~=skin then c.rockSkin,c.overprint=skin,id end
                    elseif not built and Rubble.loose(ts,id) then
                        c.stone=true
                    elseif not built and not island and
                        ((id==0x29f and g:mid(x,z+1)==0x2a7) or
                        (id==0x2a7 and (g:mid(x,z-1)==0x29f or g:mid(x,z-1)==0x2a7))) then
                        -- Both halves contain overlapping painted stones.
                        -- Read the unoccluded rock samples of the same bank.
                        c.stone,c.tower,c.rockSkin=true,true,id==0x29f and 0x282 or 0x283
                    else
                        c.cliff=true
                        if built and id==0x28c then g:glow(x+.5,z+.75,2.4,2.36,.41,.30,.13) end
                        local tile=Art.tile(ts,id)
                        if tile and not built then
                            if tile.geology==nil then
                                local n=0
                                for i=1,13,4 do for j=1,13,4 do
                                    if palette[Art.pixel(ts,tile,i,j)] then n=n+1 end
                                end end
                                local trim=Art.twin(ts,tile,trims)
                                tile.geology=(trim or n>=10) and id~=0x28c and id~=0x28e and id~=0x295
                            end
                            c.crag=tile.geology
                            local below=g:behavior(x,z+1)
                            if (id==0x293 or id==0x295) and
                                (g:behavior(x-1,z)==0x60 or g:behavior(x+1,z)==0x60) then c.crag=true end
                            if id==0x28c and (below==0x60 or below==0x13) then
                                c.crag=true
                                c.mouth=below==0x60
                                if c.mouth then
                                    local foot=g:at(x,z+1)
                                    foot.entry=true
                                end
                            end
                        end
                    end
                elseif c.coll==0 and (c.beh==0 or c.beh==12 or c.beh==0x2b) or c.coll==0x2b and c.beh==8 then
                    count[id]=(count[id] or 0)+1
                    if count[id]>max then max,mid=count[id],id end
                    floors[id]=c.beh
                elseif c.coll==0 and (c.beh==0x23 or c.beh==0x32) then
                    floors[id]=c.beh
                end
            end
        end
    end
    if built and count[0x288] then mid=0x288 end
    g.geology={floor=mid,top=top,wall=side,sky=sky,built=built,floors=floors,soils={}}
end
local function materials(g,c,x,z)
    local t=g.geology
    if c.crag then
        local u,v=g:sample(c.rockTop or t.top)
        local a,b=g:sample(c.rockFace or t.wall)
        -- The shorter landing exposes only the crest and upper face.
        if u and a then return u,v,1,1,a,b,1,c.lowBank and 10/16 or 1 end
    end
    if t.built then
        if c.mid>=0x2a0 and c.mid~=0x2ac and c.mid~=0x2af then
            return Ruins.materials(g,c,x,z)
        end
        return x,z,1,.53,x,z+.53,1,.47
    end
    return x,z,1,.69,x,z+.58,1,.42
end
-- When art for an opening occupies two cells, turn the top into a
-- portal in the rock face. The walkable cell keeps a level threshold.
local mouth=module("archway")
local walls={
    rock=true,
    terrain=true,occupied=wall,foot=.018,lip=.073,inset=.145,radius=.264,
    bevel=.185,split=.28,shade=1.16,contact=.54,floor=base,
    height=crest,materials=materials
}
-- On raised paths the outer row of cliff tiles is mostly sloping
-- face. Leave the walking surface and its painted transition intact.
local banks=setmetatable({radius=7/16,inset=6/16,lip=4/16,pixelRim=true},{__index=walls})
local panels={
    occupied=wall,foot=.002,lip=.005,inset=.035,radius=.078,
    bevel=.063,split=.205,shade=1.07,contact=.43,floor=base,
    height=function() return .84 end,materials=materials
}
-- Some floors leave the native matte between their chambers instead of
-- painting rock. It is solid darkness rather than a drop. Raise it to
-- the border height so a back wall is the face of a mass and the
-- chambers are pockets in it. Keep it level in front of a chamber,
-- where a raised block would hide the first row from the camera.
-- Elsewhere the matte only lies beyond painted rock and stays open.
-- Read the whole layout, since a patch may not reach the chambers.
local chambered=setmetatable({},{__mode="k"})
local dirs={{-1,0},{1,0},{0,-1},{0,1}}
local function blank(ts,id) return id and Art.extent(ts,id).n==0 end
local function chambers(g)
    local l=g.layout
    if not l then return false end
    local rev=l._revision
    local cached=chambered[l]
    if cached and cached.revision==rev then return cached.found end
    local ts,found=g.sources[g.primary],false
    for j=0,l.height-1 do
        for i=0,l.width-1 do
            local coll=l:collAt(i,j)
            if coll~=7 and coll~=255 and not blank(ts,l:midAt(i,j)) then
                for _,d in ipairs(dirs) do
                    local a,b=i+d[1],j+d[2]
                    if a>=0 and b>=0 and a<l.width and b<l.height and blank(ts,l:midAt(a,b)) then
                        found=true
                        break
                    end
                end
                if found then break end
            end
        end
        if found then break end
    end
    chambered[l]={revision=rev,found=found}
    return found
end
local function matte(g,x,z)
    local c=g:at(x,z)
    if not c then return false end
    if not c.void then return c.extent and c.extent.n==0 or false end
    local ts=c.mid and g.sources[c.pair]
    return ts and blank(ts,c.mid) or false
end
local function darkness(m,g,x,z,fill)
    local open=false
    for j=z-2,z-1 do
        local n=g:at(x,j)
        if n and not n.void and not matte(g,x,j) then open=true end
    end
    if open or fill<=0 then
        m:solid({x,0,z},{x+1,0,z},{x+1,0,z+1},{x,0,z+1},0,1)
    else
        m:box({x,0,z},{x+1,fill,z+1},0,1)
    end
end
-- The darkness around a floating chamber meets several levels at once.
-- The median leaves the least wall exposed. Keep a real cap height even
-- when the middle two samples disagree.
function Cave.borderHeight(caps,default)
    if #caps==0 then return default end
    table.sort(caps)
    return caps[math.ceil(#caps/2)]
end
-- Every piece of one floor has this shade, including the ground that
-- is restored under a stone or a ladder.
local light=1.09
function Cave.draw(m,g)
    local s=g.survey or g
    Steps.plan(g)
    Plateau.plan(g,stairEdge,loose)
    classify(g)
    Forms.join(g)
    Plateau.join(g,wall)
    local function outside(x,z)
        local c=g:at(x,z)
        return c and (c.void or c.coll==255)
    end
    if not (g.geology.sky or g.geology.built) then
        for z=s.z0,s.z1 do
            if g.checkpoint and (z-s.z0)%4==0 then g.checkpoint(g) end
            for x=s.x0,s.x1 do
                if outside(x,z) then
                    local c=g:at(x,z)
                    local stamp=c.mid==g.geology.top and c.mid or Forms.fill(c.pair,g.geology.top)
                    if c.mid==stamp or c.mid==0x71 and stamp==0x351 then c.fillStamp=stamp end
                end
            end
        end
    end
    if not g.geology.built then
        if g.relief then
            for z=s.z0,s.z1 do
                if g.checkpoint and (z-s.z0)%4==0 then g.checkpoint(g) end
                for x=s.x0,s.x1 do
                    local c=g:at(x,z)
                    if c.cliff then Forms.relief(g,x,z,c) end
                end
            end
        end
        for z=s.z0,s.z1 do
            if g.checkpoint and (z-s.z0)%4==0 then g.checkpoint(g) end
            for x=s.x0,s.x1 do
                local c=g:at(x,z)
                c.rearRim=c.plate and Forms.rearRim(g.sources[c.pair],c.soil or c.mid,g.geology.top,g.geology.floor) and true
            end
        end
        Banks.plan(g,wall)
    end
    local caps,flat={}
    for z=s.z0,s.z1 do
        if g.checkpoint and (z-s.z0)%4==0 then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if c.layered and c.rockScale==0 then flat=true
            elseif c.bankEdges and c.bankEdges[1]==1 and c.bankEdges[3]==1 and c.bankEdges[2]==1 and c.bankEdges[4]==1
                and not outside(x,z) and (outside(x-1,z) or outside(x+1,z) or outside(x,z-1) or outside(x,z+1)) then
                caps[#caps+1]=c.bankBase+(c.bankRise or c.lowBank or g.bankHeight)
            end
        end
    end
    local fill=flat and 0 or Cave.borderHeight(caps,g.bankHeight)
    g.fillHeight=fill
    for z=s.z0,s.z1 do
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if c and c.outlet then
                local below=g:at(x,z+1)
                c.springPool=below and below.plate or 0
            end
        end
    end
    if g.survey then g:crop() end
    if g.geology.sky then Forms.sky(m,g) end
    local profile=g.geology.built and panels or walls
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            -- A dense row of bevelled rock can exhaust a streaming slice.
            if g.checkpoint and (x-g.x0)%6==0 then g.checkpoint(g) end
            local c=g:at(x,z)
            if c.plate then Plateau.begin(m,g,c) end
            -- The host repeats the layout's perimeter beyond collision bounds.
            -- Draw only the rock fill. Sky and empty stamps keep their own backdrop.
            if c.outer then Banks.draw(m,g,x,z,c)
            elseif not g.geology.built and not g.geology.sky and matte(g,x,z) and chambers(g) then
                darkness(m,g,x,z,fill)
            elseif c.doorRug then
                m:floor(x,z,1,1,0)
                Shell.exit(m,g,x,z)
            elseif c.fringe then
                -- The threshold geometry includes its continuation.
                c.trim=true
            elseif c.trim then
                Shell.cutFloor(m,g,x,z,nil,nil,0,light)
            elseif c.tread then Steps.tile(m,g,x,z,c)
            elseif c.object and c.object.key=="wooden_sign" then
                -- The sign and its shadow are printed on cave soil.
                -- Keep the local floor under the shared freestanding mesh.
                local u,v=g:sample(g.geology.floor)
                m:floor(x,z,1,1,0,u,v,light)
                module("streets").sign(m,g,x,z,c,0)
            elseif c.ladder then Ladders.draw(m,g,x,z,c,Forms.rim,light)
            elseif c.form then Forms.draw(m,g,x,z,c,light)
            elseif c.entry then base(m,g,x,z)
            elseif c.layered then
                local first=#m.vertices+1
                Forms.band(m,g,x,z)
                Banks.collectNormals(m,first)
            elseif c.cliff then
                if not Banks.draw(m,g,x,z,c) then
                    if not g.geology.built then abut(m,g,x,z) end
                    C.cell(m,g,x,z,c.crag and banks or profile,c)
                    if c.mouth then mouth(m,g,x,z,g.geology.wall) end
                end
                if c.panel or c.outlet then Forms.detail(m,g,x,z,c) end
            elseif c.stone then Rubble.cave(m,g,x,z,c,Forms.rim,light)
            elseif ground(g,x,z) and g.geology.built and c.coll==0x2b then
                -- Remove the painted tops and shadows of the standing
                -- partitions. The physical wall supplies both.
                local u,v=g:sampleOr(g.geology.floor,x,z)
                m:floor(x,z,1,1,0,u,v,1.08)
            elseif ground(g,x,z) and not Water.tile(m,g,x,z,c) then
                if c.extent.n<256 then Shell.cutFloor(m,g,x,z,nil,nil,0,light)
                elseif not Forms.rim(m,g,x,z,c) then m:floor(x,z,1,1,0,x,z,light) end
            end
            if c.plate then Plateau.finish(m,g,c,x,z) end
        end
    end
    Banks.smooth(m,g)
end
return Cave
