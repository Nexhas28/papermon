-- Tile signatures are local to the two tilesets currently on screen. Require
-- the lintel above each door too, since different towns reuse the same IDs.
local _,module=...
local Rooftops=module("rooftops")
local Annex=module("annex")
local B = {}
local mart, centre, home, lab, cottage, gym = 1,2,3,4,5,6
local shapes = {}
local function shape(door, lintel, left, w, d, roofRows, kind, tail)
    shapes[door] = shapes[door] or {}
    shapes[door][lintel] = {left,w,d,roofRows,kind,tail}
end
shape(0x062,0x03a,2,4,4,2,mart)
shape(0x062,0x05a,2,5,5,3,centre)
shape(0x2a3,0x299,1,5,5,3,home)
shape(0x2ac,0x2c2,3,7,5,3,lab)
shape(0x299,0x291,1,5,4,3,cottage)
shape(0x15b,0x153,3,7,5,3,gym)

-- Signature records pair each doorway with its lintel and a neighbouring
-- tile. Side tiles prevent unrelated secondary tilesets matching the pair.
local function plan(door, lintel, side, offset, w, d, split, top, tail)
    shape(door,lintel,offset,w,d,math.floor(split/16+.5),7,tail)
    local spec=shapes[door][lintel]
    spec.side,spec.split,spec.top=side,split,top
    return spec
end
plan(0x30f,0x339,0x340,3,7,7,16,0).landmark="tower"
plan(0x2cc,0x2c3,0x2cb,3,7,8,16,0)
plan(0x2b3,0x2ab,0x2b2,5,11,7,69,8) -- museum
plan(0x2ce,0x293,0x29b,2,5,4,47,1)
plan(0x2ce,0x2c6,0x2bf,1,5,4,46,10)
plan(0x298,0x290,0x2c1,2,7,4,42,8) -- coastal houses
plan(0x296,0x28e,0x295,1,4,6,58,8,1)
plan(0x2a2,0x29a,0x2a1,2,5,4,43,9)
plan(0x29e,0x2a7,0x2b8,1,4,4,42,9,1)
plan(0x29e,0x2d9,0x2e0,1,5,4,39,1,1)
plan(0x294,0x28c,0x2aa,2,9,10,69,1).shopfronts={{10,29},{50,94},{114,133}}
plan(0x03d,0x2ff,0x30c,3,7,8,57,9)
plan(0x03d,0x315,0x2e5,1,4,5,43,9)
local hall=plan(0x15b,0x2c9,0x2bd,3,7,5,46,9)
hall.arcade="Game Corner"
hall.piers={-16,8,width=8,depth=6}
plan(0x15b,0x2c7,0x2c3,1,3,4,32,9).arcade="Prize Exchange"
plan(0x2d2,0x2ca,0x2d1,2,6,6,65,0) -- Safari gate
plan(0x2bf,0x2b1,0x2b8,1,5,4,42,9)
plan(0x2bf,0x2b7,0x2c7,2,6,5,58,9)
plan(0x293,0x28b,0x2a5,3,7,4,29,0).landmark="mansion"
plan(0x2ad,0x2bb,0x2ba,3,7,4,26,2).landmark="islandLab"
plan(0x15b,0x314,0x31b,5,11,7,63,0)
plan(0x2bc,0x2b4,0x2bb,4,9,15,84,8)
plan(0x284,0x2bf,0x2ae,1,4,5,44,9).slopedEnds=true
-- The five-wide entrance shares the flat deck and striped ends of its annexes.
plan(0x284,0x2b7,0x28b,2,5,5,44,9).slopedEnds=true
plan(0x333,0x32b,0x33f,3,6,5,52,10)
plan(0x2eb,0x2e3,0x2ea,3,7,6,69,10).structure=Rooftops.network
plan(0x297,0x28f,0x296,1,5,4,43,9)
plan(0x297,0x389,0x296,1,5,4,43,9)
plan(0x29b,0x293,0x29a,2,5,4,39,2).deck=Rooftops.arcadeDeck
plan(0x2b9,0x2b1,0x2b8,1,4,4,43,9)
plan(0x29a,0x292,0x299,1,5,4,43,9)
plan(0x29a,0x314,0x30d,1,5,4,43,9)
plan(0x30c,0x292,0x299,1,5,4,43,9)
plan(0x03d,0x035,0x007,3,5,3,29,1).shoulder=12
plan(0x03d,0x067,0x064,1,4,4,39,2).levelRoof=true
plan(0x298,0x2fe,0x2fd,2,5,5,45,9).slopedEnds=true
plan(0x31a,0x321,0x329,4,9,6,49,6)
plan(0x15b,0x2be,0x2c5,4,9,6,49,0)
plan(0x298,0x2da,0x2e1,2,5,4,42,2).chimney=true
plan(0x33d,0x2d9,0x33c,1,3,4,39,7).structure=Rooftops.stone
plan(0x2e1,0x2d9,0x2e0,1,3,4,39,7).structure=Rooftops.stone

local function footprint(grid,x,z,code,match)
    local left,w,d,rows,kind,tail=unpack(match)
    local side=grid:mid(x-1,z)
    local split,top=match.split,match.top
    -- A roof may start on a neighbouring map. The owner's coordinate
    -- origin changes as the player crosses the boundary. Clip only if
    -- the top row is actually absent from the connected artwork.
    local clipped=kind==centre and grid:mid(x,z-3)==0x04a and not grid:covered(x,z-d+1)
    if clipped then d=4 end
    if kind==gym then
        local edge=grid:mid(x+2,z)
        if edge==0x15e or edge==0x2bf then w=6
        elseif grid:mid(x+4,z)==0x15e then w=8 end
    elseif kind==cottage then
        if side==0x298 then tail=1 elseif side~=0x29d then return end
    elseif kind==home and side~=0x2a0 then return
    elseif kind==lab and side~=0x2d8 then return
    elseif code==0x03d and grid:mid(x,z-1)==0x035 then
        if side==0x03c then left=1 elseif side~=0x007 then return end
    elseif code==0x2bf and side==0x2cc then
        left,w,d,rows,split,top=1,5,4,3,42,8
    elseif match.side and match.side~=side then return
    elseif code==0x29a and grid:mid(x,z-3)==0x308 then w=3
    elseif code==0x284 and grid:mid(x+2,z)==0x2c0 then w=3
    elseif code==0x294 and grid:mid(x-2,z)~=0x2a9 then return
    elseif code==0x298 and w==7 and grid:mid(x+3,z)==0x2ba then w=6
    elseif code==0x29e and grid:mid(x+3,z)==0x2f4 then w=5 end
    if x-left<grid.x0 or x-left+w-1>grid.x1 or z-d+1<grid.z0
        or z+(tail or 0)>grid.z1 then return end
    return {x=x-left,z=z-d+1,w=w,d=d,roofRows=rows,type=kind,doorX=x,
        tail=tail,top=top,split=split,shoulder=match.shoulder,levelRoof=match.levelRoof,
        chimney=match.chimney,slopedEnds=match.slopedEnds,shopfronts=match.shopfronts,arcade=match.arcade,piers=match.piers,
        landmark=match.landmark,structure=match.structure,deck=match.deck,code=code,clip=clipped and 16 or 0}
end

-- Decorative blocks have no animated door. Read their corners from the
-- same grid so row houses, skyscrapers and route checkpoints are raised
-- even when their doors sit along a neighbouring street.
local function extra(grid,x,z,code)
    local function id(dx,dz) return grid:mid(x+dx,z+dz) end
    local function block(w,d,split,top,flat)
        if x+w-1>grid.x1 or z+d-1>grid.z1 then return end
        return {x=x,z=z,w=w,d=d,top=top,split=split,flat=flat,blank=true,
            roofRows=math.floor(split/16+.5),type=8,doorX=x+math.floor(w/2),code=code}
    end
    if code==0x044 and id(1,0)==0x045 and id(0,1)==0x04c then
        local w=2
        while id(w-1,0)==0x045 and w<=8 do w=w+1 end
        if w<5 or id(w-1,0)~=0x046 then return end
        local split=2
        while id(0,split)==0x04c and split<6 do split=split+1 end
        if id(0,split)~=0x183 then return end
        if id(0,split+1)==0x044 then
            local b=block(w,split+1,split*16-3,1,true)
            if b then b.roofOnly=true end
            return b
        end
        local d=split+3
        if id(0,d-1)==0x05c then d=d+1 end
        return block(w,d,split*16+15,1,true)
    elseif code==0x2a0 and id(0,1)==0x2a8 and id(0,2)==0x2b0 and id(1,2)==0x2b1 then
        if id(4,3)==0x2ba then return block(5,4,42,8) end
        if id(5,3)==0x2ba then return block(6,4,42,8) end
        if id(3,3)==0x2ac then return block(4,4,42,9) end
    elseif code==0x2c2 and id(1,0)==0x2c3 and id(4,0)==0x2c5 and id(0,3)==0x2ad then
        return block(5,4,42,9)
    elseif code==0x02c and id(0,1)==0x034 and id(5,0)==0x02f and id(5,2)==0x03f then
        local b=block(6,3,29,1)
        if b then b.slopedEnds=true end
        return b
    elseif (code==0x295 or code==0x2dc or code==0x308) and
            id(0,1)==0x29d and id(1,1)==0x29e and id(0,2)==0x2a5 then
        local wall=id(0,3)
        local b
        if wall==0x298 and id(1,3)==0x299 and id(0,4)==0x2a0 then
            b=block(4,5,44,9)
        elseif wall==0x2a0 or wall==0x2e6 then
            b=block(4,4,44,9)
        end
        if b then b.slopedEnds=true end
        return b
    elseif code==0x281 and id(1,0)==0x282 and id(4,0)==0x286 and id(0,5)==0x2a0 then
        return block(5,6,44,2,true)
    elseif (code==0x2d9 or code==0x2ed or code==0x336 or code==0x310)
            and id(0,1)==0x2e0 and id(1,1)==0x2e1 then
        if id(0,2)==0x2e8 then
            if id(0,4)==0x2f8 then return block(4,5,43,9,true) end
            if id(0,5)==0x2f8 then return block(4,6,43,9,true) end
            if id(0,3)==0x310 then return block(4,3,31,9,true) end
        elseif id(0,3)==0x2e8 and id(0,7)==0x2f8 then
            return block(id(4,0)==0x2dc and 5 or 7,8,57,9,true)
        end
    end
end

function B.detect(grid)
    local result = {}
    for z=grid.z0,grid.z1 do
        if grid.checkpoint and (z-grid.z0)%4==0 then grid.checkpoint(grid) end
        for x=grid.x0,grid.x1 do
            local code = grid:mid(x,z)
            local byDoor = shapes[code]
            local match = byDoor and byDoor[grid:mid(x,z-1)]
            if match and (grid:behavior(x,z)==0x69 or grid:behavior(x,z)==0x60) then
                local b=footprint(grid,x,z,code,match)
                if b then result[#result+1]=b end
            elseif code==0x044 or code==0x04c or code==0x02c or code>=0x280 then
                local b=Annex.detect(grid,x,z,code) or extra(grid,x,z,code)
                if b then result[#result+1]=b end
            end
        end
    end
    if grid.gatehouses then module("gatehouse").join(grid,result) end
    -- Classify a roof by its load-bearing courses, even if a fence,
    -- another roof or a path is painted into the upper row.
    for _,a in ipairs(result) do
        if grid.checkpoint then grid.checkpoint(grid) end
        if a.landmark then a.model=module("models")[a.landmark] end
        if a.type==gym then a.model=module("models").gym end
        if a.blank and a.code==0x044 then
            module("portico").scanSides(grid,a)
            if a.sideDoors then a.model=module("models").checkpoint end
        end
        Rooftops.scan(grid,a)
        -- The same tiled deck spans both the row houses and the taller wings.
        local course=a.d==8 and 3 or 2
        a.terrace=a.split and grid:mid(a.x,a.z+1)==0x2e0 and grid:mid(a.x+1,a.z+1)==0x2e1
            and grid:mid(a.x,a.z+course)==0x2e8 and grid:mid(a.x+a.w-1,a.z+course)==0x2ec
        a.ribbed=a.d==4 and grid:mid(a.x,a.z+1)==0x2a8 and
            grid:mid(a.x+1,a.z+1)==0x2a9 and grid:mid(a.x,a.z+2)==0x2b0 and
            grid:mid(a.x+a.w-1,a.z+2)==0x2b2
        if a.ribbed then
            a.bays={}
            local function addBay(x)
                local last=a.bays[#a.bays]
                if not last or x>=last+24 then a.bays[#a.bays+1]=x end
            end
            for dx=0,a.w-1 do
                local id=grid:mid(a.x+dx,a.z+3)
                if id==0x2bd or id==0x2b6 or id==0x2be then
                    local x=dx*16+(id==0x2b6 and 1 or 9)
                    addBay(x)
                    -- Paired windows share a continuation tile, so the
                    -- second frame can start without its own tile marker.
                    if a.blank and dx*2+3==a.w then addBay(x+24) end
                end
            end
        end
        for _,b in ipairs(result) do
            if a.x+a.w==b.x and math.min(a.z+a.d,b.z+b.d)>math.max(a.z,b.z) then
                a.neighbors=a.neighbors or {}
                a.neighbors[#a.neighbors+1]=b
            end
        end
    end
    for _,north in ipairs(result) do
        -- A stacked roof can hide both storeys of the next bay. Continue
        -- the intact row visually without claiming the southern building's tiles.
        if north.terrace and north.blank and north.d==5 and not north.equipment then
            for _,bay in ipairs(north.neighbors or {}) do
                if bay.terrace and bay.d==3 and bay.w==north.w and bay.z==north.z+1 then
                    bay.copyFrom={x=north.x,z=north.z,d=north.d}
                end
            end
        end
        -- Divide the combined roof run in the same proportion as the
        -- painted sheets. Keep the outside edges and both doorways fixed.
        if north.roofOnly and north.sideDoors then
            for _,south in ipairs(result) do
                if south.sideDoors and north.x==south.x and north.w==south.w and north.z+north.d==south.z then
                    local height=south.d*16-south.split-1
                    local sheet=north.d*16-1
                    local rear=math.min(sheet+3,52)
                    local run=(rear+south.d*16)*sheet/(sheet+south.split)
                    north.joinFront,south.joinRear=run-rear,run-rear
                    north.eaveHeight=height+4
                    -- The northern stamp has no wall pixels of its own.
                    -- Its twin supplies the window, brick and footing rows.
                    north.wallFoot=(north.d+south.d)*16
                    break
                end
            end
        end
    end
    return result
end

-- Sculpt in pixel units. Each UV coordinate is in the original 16 px tile
-- grid. Depth is measured back from the southern edge of the doorway.
local function builder(m,b,source)
    source=source or b
    local p={w=b.w*16,door=(b.doorX-b.x)*16,kind=b.type,clip=(b.clip or 0)>0}
    local base=b.support or 0
    function p.v(x,y,d) return {b.x+x/16,base+y/16,b.z+b.d-d/16} end
    function p.box(x,y,d,X,Y,D,c,l)
        m:box(p.v(x,y,D),p.v(X,Y,d),c,l)
    end
    function p.skin(a,c,e,f,u,v,w,h,l,kind)
        m:quad(a,c,e,f,source.x+u/16,source.z+(v-(source.clip or 0))/16,w/16,h/16,l or 1,nil,kind or 10)
    end
    p.solid=function(a,c,e,f,rgb,l,closed) m:solid(a,c,e,f,rgb,l,closed) end
    function p.solidTri(v1,v2,v3,rgb) m:triangle(v1,v2,v3,rgb) end
    function p.tri(a,c,e,u,v,U,V,s,t,l)
        local ox,oz=source.x,source.z-(source.clip or 0)/16
        m:tri(a,c,e,ox+u/16,oz+v/16,ox+U/16,oz+V/16,ox+s/16,oz+t/16,l,nil,10)
    end
    function p.bounds(l,r,front,rear,h)
        b.envelope={left=b.x+l/16,right=b.x+r/16,front=b.z+b.d-front/16,
            rear=b.z+b.d-rear/16,height=base+h/16,base=base}
    end
    function p.front(x,y,d,X,Y,u,t,w,h,l,kind)
        p.skin(p.v(x,Y,d),p.v(X,Y,d),p.v(X,y,d),p.v(x,y,d),u,t,w,h,l,kind)
    end
    function p.roof(x,X,d,D,y,Y,u,t,w,h,l)
        p.skin(p.v(x,Y,D),p.v(X,Y,D),p.v(X,y,d),p.v(x,y,d),u,t,w,h,l)
    end
    -- Give the first and last two pixels of the siding their own faces.
    -- They tile in depth without copying doors or windows to the sides.
    function p.walls(x,X,d,D,H,u,t,w,h,skirt)
        p.bounds(x,X,d,D,H)
        if b.elevation then return b.elevation(p,b,x,X,d,D,H) end
        if b.shopfronts then return module("storefront")(p,b,x,X,d,D,H) end
        if b.back and b.gate then
            module("gatehouse").front(p,b,x,X,d,H)
        elseif skirt then
            -- Preserve all upper storeys at their original coordinates.
            -- Only the low course loses the painted ground at its foot.
            local band=math.min(h-1,skirt+13)
            local y=band*H/h
            p.front(x,0,d,X,y,u,t+h-band,w,band-skirt,1.10)
            p.front(x,y,d,X,H,u,t,w,h-band,1.10)
            h=h-skirt
        else p.front(x,0,d,X,H,u,t,w,h,1.10) end
        if b.back then return module("gatehouse").returns(p,b,x,X,d,D,H) end
        local v=p.v
        p.skin(v(X,H,D),v(x,H,D),v(x,0,D),v(X,0,D),u,t,w,h,.86)
        p.skin(v(x,H,D),v(x,H,d),v(x,0,d),v(x,0,D),u+2,t,2,h)
        p.skin(v(X,H,d),v(X,H,D),v(X,0,D),v(X,0,d),u+w-4,t,2,h)
    end
    return p
end
local steel,dark,white=0x9caec3,0x45495f,0xe6ecf3
local function pane(p,x,y,w,h,t)
    p.box(x-.45,y-.4,1.65,x+w+.45,y+h+.4,3.2,dark)
    p.front(x,y,1.58,x+w,y+h,x,t,w,h,1.24,14)
    p.box(x-.7,y-.9,1.15,x+w+.7,y,3.2,white)
end

local houseRoof={front=3,wall=31,edge=35,top=41,start=9,cap=14,fascia=40,repeatRows=24}
local gateRoof={front=2,wall=15,edge=20,top=24,start=0,fascia=24}

local function drawSlopedEnds(p,run,depth,roof)
    local w,v=p.w,p.v
    local front,rear,h=roof.front,depth-2,roof.wall
    -- Annex walls are already mapped by drawBlock. Houses and gates
    -- skip the three rows of fascia and five rows of painted shadow.
    local row=roof.wallRow or roof.fascia+8
    local inset=roof.inset or 2
    if not roof.wallRow then p.walls(2,w-2,front,rear,h,2,row,w-4,h) end
    local edge=roof.edge-3+(roof.top-roof.edge)*inset/run
    local high=roof.top-3
    -- On annexes the sloping roof still covers the outer columns at
    -- the wall split. Extend the clear wall pixel between the windows.
    local siding=roof.wallRow and w/2
    local function bay(x,X,y,Y,u,width)
        if siding then u,width=siding,1 end
        u,width=u or x,width or X-x
        p.skin(v(x,y,front),v(X,Y,front),v(X,h,front),v(x,h,front),u,row,width,1,1.10)
        p.skin(v(w-x,y,rear),v(w-X,Y,rear),v(w-X,h,rear),v(w-x,h,rear),u,row,width,1,.86)
    end
    bay(inset,run,edge,high)
    if run>=16 then
        bay(run,w-run,high,high,4,1)
    else
        bay(run,16,high,high)
        bay(16,w-16,high,high,4,1)
        bay(w-16,w-run,high,high)
    end
    bay(w-run,w-inset,high,edge)
    local sideWidth=siding and 1 or 2
    p.skin(v(inset,edge,rear),v(inset,edge,front),v(inset,h,front),v(inset,h,rear),siding or 4,row,sideWidth,1)
    p.skin(v(w-inset,edge,front),v(w-inset,edge,rear),v(w-inset,h,rear),v(w-inset,h,front),siding or w-6,row,sideWidth,1)
    Rooftops.slopedEnds(p,run,depth,roof)
end

local function drawHome(p)
    drawSlopedEnds(p,12,56,houseRoof)
    -- Trim and frame the actual upstairs and downstairs window sprites.
    for _,x in ipairs({3,72}) do
        p.box(x,1,2,x+4,houseRoof.wall,3.1,steel)
        p.front(x,1,1.95,x+4,houseRoof.wall,x,48,4,houseRoof.wall-1,1.13)
    end
    p.box(7,17,2,73,18,3.1,steel)
    pane(p,17,22,22,9,48)
    pane(p,41,22,22,9,48)
    pane(p,41,6,22,9,64)
    p.box(15.7,0,1.8,31.3,16.5,3.2,dark)
    p.front(16,0,1.7,31,16,16,63,15,16,1.1)
    p.box(15.5,0,.2,31.5,1,3.2,steel)
end

local function drawLab(p)
    p.walls(1,111,3,51,32,1,47,110,32)
    p.box(.3,31,.8,111.7,32.9,53,dark)
    p.front(.3,31,.73,111.7,33,1,46,110,2)
    -- Split skylight grid to remove the baked vent, then build it in relief.
    p.roof(.3,79,.8,53,33,33,1,9,78,37)
    p.roof(79,103,.8,53,33,33,55,9,24,37)
    p.roof(103,111.7,.8,53,33,33,103,9,8,37)
    p.box(.3,33,.8,2,34.5,53,steel)
    p.box(110,33,.8,111.7,34.5,53,steel)
    p.box(1,33,51,111,34.5,53,steel)
    p.box(1,33,.8,111,34,2,steel)
    p.box(80,33,16,102,36,39,dark)
    p.box(82,36,17,100,47,37,0x79394d)
    p.front(82,36,16.9,100,47,82,24,18,10)
    p.box(81,46,16,101,49,38,0x914553)
    p.roof(81,101,16,38,49.05,49.05,82,10,18,15)
    for _,x in ipairs({17,73}) do
        pane(p,x,5,22,8,66)
        p.box(x-1,13,-1,x+23,16,3.2,0x944f5e)
        p.front(x-1,13,-1.1,x+23,16,x-1,62,24,4)
        p.roof(x-1,x+23,-1,3.2,16.05,16.05,x-1,62,24,3)
    end
    for _,x in ipairs({11,27,75,91}) do
        p.front(x,19,1.95,x+10,29,x,50,10,10,1.23,14)
    end
    p.front(48,0,1.8,64,16,48,63,16,16,1.1)
    p.box(48,0,.25,64,1,3.2,steel)
end

-- Distinct roof profiles for the service buildings. Their tile stamps
-- share a door but have different eave widths, sign heights and offsets.
local function beveledRoof(p,H,front,depth,rise,paint,shadow,tile,rt,rw)
    local W,v,s=p.w,p.v,p.skin
    -- Eave, fascia, shoulders and crown meet on identical edge loops.
    -- The four side panels are planar. No quad may span a corner crease.
    local Y=H+rise-5.38
    local function loop(x,d,D,r,y)
        return {v(x+r,y,d),v(W-x-r,y,d),v(W-x,y,d+r),v(W-x,y,D-r),
            v(W-x-r,y,D),v(x+r,y,D),v(x,y,D-r),v(x,y,d+r)}
    end
    local soffit=loop(.87,front+.56,depth-.54,4.14,H-1.08)
    local lip=loop(.31,front,depth,4.7,H+.21)
    local eave=loop(.31,front,depth,4.7,Y)
    local bevel=loop(1.11,front+.8,depth-.8,4.5,Y+1.85)
    local upper=loop(7,front+5.7,depth-5.7,0,Y+5.38)
    for i=1,8 do
        local j=i%8+1
        p.solid(lip[i],lip[j],soffit[j],soffit[i],shadow)
        p.solid(eave[i],eave[j],lip[j],lip[i],paint,i%2==1 and 1 or 1.07)
        p.solid(bevel[i],bevel[j],eave[j],eave[i],tile,.93)
        if i%2==0 then
            local u=p.kind==centre and 8 or 5
            p.tri(upper[i],bevel[j],bevel[i],u,rt+10,u+1,rt+13,u,rt+13)
        elseif i==1 and rw then
            s(upper[1],upper[2],bevel[2],bevel[1],11,rw,4,3,1.05)
        else
            p.solid(upper[i],upper[j],bevel[j],bevel[i],tile)
        end
    end
    return Y+5.38,front+5.7,depth-5.7
end

local function drawShop(p)
    local red=p.kind==centre
    local W,H=p.w,red and 29 or 23
    local sourceH=red and 27 or 18
    local f=red and 52 or 45
    local rw=red and 44 or 36
    local rt=red and (p.clip and 16 or 11) or 3
    local sx,sy=red and 24 or 16,red and 46 or 30
    local L,R=sx,sx+32
    local v,s=p.v,p.skin
    local door=p.door
    local paint=red and 0xad272f or 0x315e9d
    local wallDepth=red and 54 or 48
    -- A party wall meets the straight side, behind the angled return.
    -- Using the narrower front span here would bury both chamfers.
    p.bounds(1,W-1,11,wallDepth,H)
    -- In the flat artwork the outer eight columns already contain the
    -- projected corner, including a diagonal outline and ground pixels.
    -- Wrap clean horizontal courses around the real bevel instead. The
    -- door, plaque and upper windows each have a single front placement.
    local post=24
    local bottom=f+sourceH
    local function wall(x,d,X,D,window)
        local light=d==D and d==5 and 1.10 or 1
        local function band(y,Y,u,t,w,h)
            s(v(x,Y,d),v(X,Y,D),v(X,y,D),v(x,y,d),u,t,w,h,light)
        end
        band(0,5,8,bottom-5,16,5)
        if red then
            band(5,14,57,bottom-15,14,10)
            band(14,H,window or 8,f,window and 16 or 2,12)
        else
            band(5,14,49,bottom-14,5,9)
            band(14,H,49,f,5,4)
        end
    end
    wall(1,wallDepth,1,11)
    wall(1,11,7,5)
    wall(7,5,post,5,8)
    wall(post,5,R,5)
    wall(R,5,W-7,5,56)
    wall(W-7,5,W-1,11)
    wall(W-1,11,W-1,wallDepth)
    wall(W-1,wallDepth,1,wallDepth)
    p.box(post,0,2.4,R,H,5.1,steel)
    -- Keep the painted tail of the crest out of the doorway surround.
    local doorRow=bottom+1-16
    p.front(post,0,2.35,R,16,post,doorRow,R-post,16,1.14)
    p.front(post,16,2.35,R,H,red and 8 or 49,f,red and 2 or 5,red and 11 or 2,1.14)
    p.box(door-.8,0,1.65,door+16.8,16.4,3.1,dark)
    p.front(door,0,1.55,door+16,16,door,doorRow,16,16,1.2,14)
    p.box(door,0,.25,door+16,.7,2.5,steel)
    -- Project the PC and MART plaques.
    p.box(6.75,4.66,4.21,post+.25,14.4,5.14,0x737e96)
    p.box(7,5,4,post,14,5.1,white)
    p.front(7,5,3.94,post,14,8,bottom-14,post-8,9,1.21)
    local shadow=red and 0x791f34 or 0x294e82
    local tile=red and 0xcf4f42 or 0x538ec8
    local yTop,start,finish=beveledRoof(p,H,.9,wallDepth+1.6,12.51,
        paint,shadow,tile,rt,rw)
    local pixels=red and 44 or 29
    -- The two mirrored halves of the native stamp duplicate one column
    -- at the centre. Repeat the intact four-tile course across the crown.
    -- The fine border gets its own strip at each end.
    local function course(x,w,u)
        p.roof(x,x+w,start,finish,yTop,yTop,u,rt,w,pixels-rt,1.035)
    end
    course(7,1,7)
    for x=8,W-9,16 do course(x,16,12) end
    course(W-8,1,W-8)
    -- A recessed stripe under the eave and a stepped mount support the crest.
    p.box(6,H-.65,1.20,W-6,H+.23,1.60,shadow)
    p.box(L+3,H-1,-.65,R-3,H+8.7,6.91,paint)
    -- Stack discrete silhouette bands so the crest has pixel-accurate
    -- shoulders and a rounded top without projecting blue/red corners.
    for _,strip in ipairs({{0,1,13},{1,2,11},{2,3,10},{3,4,9},{4,5,2},
                             {5,6,1},{6,13,0},{13,14,1},{14,15,2},
                             {15,16,10},{16,17,11},{17,18,13}}) do
        local lo,hi,pad=unpack(strip)
        local x,X=L+pad,R-pad
        local y,h=H+14-hi,hi-lo
        p.box(x,y,-1.2,X,y+h,3.1,steel)
        p.front(x,y,-1.28,X,y+h,x,sy+lo,X-x,h,1.17,0)
    end
end

local function drawCottage(p,b)
    p.walls(2,78,3,44,21,2,43,76,20)
    p.box(.35,20,.5,79.65,22,47,dark)
    p.front(.35,20,.44,79.65,22,0,44,80,2)
    -- Replace the chimney's painted shadow under the freestanding stack.
    for _,band in ipairs({{0,46,0},{46,66,2},{66,80,66}}) do
        local a,c,u=unpack(band)
        p.roof(a,c,.5,33,22,33,u,17,c-a,27)
        p.roof(a,c,33,47,33,22,u,10,c-a,7)
    end
    for _,x in ipairs({.35,79.65}) do
        local d,D=x<1 and .5 or 47,x<1 and 47 or .5
        p.tri(p.v(x,33,33),p.v(x,22,d),p.v(x,22,D),32,18,3,41,38,41)
    end
    -- The grate occupies the top face only. Start the sides below it
    -- and sink the flashing into both pitches all the way to the eaves.
    p.box(46,23,10,66,33,31,0x795b36)
    p.front(46,24,9.95,66,33,46,33,20,7)
    p.box(48,32,12,64,43,29,0x976829)
    p.front(48,32,11.95,64,43,48,23,16,10)
    p.box(47.75,42,11.6,64.25,44,29.4,0xc58a44)
    p.roof(47.75,64.25,11.6,29.4,44.01,44.01,48,8,16,15)
    p.front(16,0,1.65,32,16,16,47,16,16,1.2)
    p.box(16,0,.2,32,1,3.2,steel)
    if not b.tail then pane(p,41,5,22,10,47)
    else
        for _,range in ipairs({{0,16},{32,79}}) do
            local x,X=unpack(range)
            p.box(x+.2,0,-6,X,8.95,3,0xba7931)
            p.front(x,0,-6.1,X,9,x,63,X-x,9)
            p.roof(x,X,-6,3,9,9,x,56,X-x,7)
        end
    end
end

-- Build in the doorway frame. Parts uses negative Z towards the rear,
-- while the building helpers measure positive depth into the facade.
local G,Parts=module("geometry"),module("parts")
local gymRoofs={}
local function gymRoof(w)
    if gymRoofs[w] then return gymRoofs[w] end
    local roof=G.new()
    local previous
    local function course(y,x,r,group)
        local f,b=-2-x,-62+x
        local ring={{x+r,y,f},{w-x-r,y,f},{w-x,y,f-r},{w-x,y,b+r},
            {w-x-r,y,b},{x+r,y,b},{x,y,b+r},{x,y,f-r}}
        if previous then
            for i=1,8 do
                local j=i%8+1
                local finish=type(group)=="table" and group[i] or group
                roof:face(previous[i],previous[j],ring[j],ring[i],finish)
            end
        else
            roof:cap(ring,{w/2,y,-32},{1,0,0},{0,0,-1},w,60,true,"ink")
        end
        previous=ring
    end
    course(31,1,3)
    course(32,0,3,"ink")
    course(34,0,3,"fascia")
    course(35,0,3,"shadow")
    course(36,0,3,"ink")
    -- The grille is the high plane. Colour breaks on the six-pixel
    -- shoulder follow one continuous fall towards the fascia.
    -- Follow the sprite clockwise from the front. Continue the dark
    -- right stripe across its mitre and keep the highlight on the left.
    course(38,3,2,{"gold","gold","rim","rim","rim","rim","rim","rim"})
    course(39,4.5,1.5,{"shadow","shadow","shadow","gold","glint","glint","glint","gold"})
    course(40,6,1,"border")
    roof:cap(previous,{w/2,40,-32},{1,0,0},{0,0,-1},w-12,48,false,"deck")
    gymRoofs[w]=roof
    return roof
end

-- Pitch the badge across the full depth of the piers. Start below
-- the eave so it cannot hide the top of the emblem at the field angle.
local function gymCanopy()
    local canopy=G.new()
    local function endPoints(x)
        return {x,16,0},{x,18,0},{x,26,-8},{x,16,-8},{x,31,-8}
    end
    local a,b,c,d,e=endPoints(0)
    local A,rightLip,C,D,E=endPoints(30)
    canopy:face(b,rightLip,C,c,"slope")
    canopy:face(a,A,rightLip,b,"lip")
    canopy:face(a,b,c,d,"side")
    canopy:face(D,C,rightLip,A,"side")
    canopy:face(d,D,A,a)
    canopy:face(D,d,c,C)
    canopy:face(c,C,E,e)
    return canopy
end

-- The sprite already projects the red stripe and dark foot around the
-- corner. Build them level in 3D so the camera supplies that bend once.
local function gymPier()
    local palette={ink=0x414a6a,shade=0x94a4b4,body=G.solid(0xacbdcd,1.08),light=G.solid(0xcddeee,1.12),
        glint=G.solid(0xf6f6ff,1.27),red=G.solid(0xcd524a,1.1),coral=G.solid(0xee9473,1.2)}
    local column=G.new()
    local function panel(x,z,X,Z,paint,stripe)
        local function band(y,Y,group)
            column:face({x,y,z},{X,y,Z},{X,Y,Z},{x,Y,z},group)
        end
        band(0,1.25,"ink")
        band(1.25,4.5,paint)
        band(4.5,6.75,stripe)
        band(6.75,13.5,paint)
        band(13.5,16,"shade")
    end
    column:face({0,0,-8},{0,0,-1},{0,16,-1},{0,16,-8},"ink")
    panel(0,-1,1.5,-1,"body","red")
    local x,z=1.5,-1
    for i,paint in ipairs({"body","light","glint","glint","shade"}) do
        local angle=i*math.pi/10
        local X,Z=1.5+5.5*math.sin(angle),-6.5+5.5*math.cos(angle)
        panel(x,z,X,Z,paint,i<3 and "red" or "coral")
        x,z=X,Z
    end
    column:face({7,0,-6.5},{7,0,-8},{7,16,-8},{7,16,-6.5},"ink")
    column:face({7,0,-8},{0,0,-8},{0,16,-8},{7,16,-8},"shade")
    return column,palette
end
local canopy,sign,columnMesh,pierPaint
local function drawGym(p,m,b)
    if not canopy then
        canopy=gymCanopy()
        sign=G.extrude({{1,0},{17,0},{18,1},{18,6},{17,7,"rim"},{1,7},{0,6},{0,1}},2)
        columnMesh,pierPaint=gymPier()
    end
    local w,v,door=p.w,p.v,p.door
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    parts:shape(gymRoof(w),{ink=0x414a6a,fascia=0x7b7b83,shadow=0x5a5a73,
        gold=0xac944a,border=0xc5ac6a,rim=0xd5c583,glint=0xdee6ee,deck=G.art(6,5,w-12,36,10)})

    -- The sprite already bends its lower trim upwards near each corner.
    -- Wrap a straight two-pixel sample instead, at the same heights as
    -- the facade, so only the change in depth lifts the trim on screen.
    p.bounds(1,w-1,8,57,31)
    local outline={{w-6,8},{w-1,13},{w-1,52},{w-6,57},{6,57},{1,52},{1,13},{6,8}}
    for i=1,#outline-1 do
        local x,d=unpack(outline[i])
        local X,D=unpack(outline[i+1])
        local corner=i%2==1
        p.skin(v(x,20,d),v(X,20,D),v(X,0,D),v(x,0,d),6,55,2,16,corner and 1.32 or 1)
        if corner then
            p.skin(v(x,31,d),v(X,31,D),v(X,20,D),v(x,20,d),6,47,2,8,1.32)
        else
            -- Repeat complete three-pane bays across each return, with
            -- equal solid margins. Never stretch glass to fill a wall.
            local length=math.abs(X-x)+math.abs(D-d)
            local count=math.floor(length/32)
            local margin=(length-32*count+8)/2
            local function strip(a,c,glass)
                local function point(t,y) return v(x+(X-x)*t/length,y,d+(D-d)*t/length) end
                p.skin(point(a,31),point(c,31),point(c,20),point(a,20),
                    glass and 8 or 37,47,glass and 24 or 2,8,1,glass and 14 or 10)
            end
            strip(0,margin)
            for bay=1,count do
                local start=margin+(bay-1)*32
                strip(start,start+24,true)
                strip(start+24,bay==count and length or start+32)
            end
        end
    end
    local function wing(l,r,x,X)
        p.front(l,20,8,x,31,l,47,x-l,8,1.11)
        p.front(X,20,8,r,31,X,47,r-X,8,1.11)
        -- Each extra column of tiles adds two eight-pixel panes.
        p.box(x,20,7,X,31,9,dark)
        p.front(x,20,6.95,X,31,x,47,X-x,8,1.23,14)
        p.box(x,19,6,X,20,8,0xcddeee)
    end
    -- Leave the sign out of the siding so its lettering appears only once.
    local function siding(l,r)
        p.front(l,0,8,r,20,l,55,r-l,16,1.11)
    end
    siding(6,18)
    siding(36,door-7)
    siding(door+23,w-6)
    p.front(18,0,8,36,5,18,67,18,4,1.11)
    p.front(18,5,8,36,14,37,56,2,3,1.11)
    p.front(18,14,8,36,20,18,55,18,5,1.11)
    wing(6,door-7,8,32)
    wing(door+23,w-6,door+32,w-8)
    parts:shape(sign,{body=0x7b7b83,rim=0xcddeee,front=G.art(18,60,18,7,10,1.2),back=false},{18,6,-7})

    -- Leave the entire live door tile behind the striped piers.
    p.box(door,0,2.5,door+16,16,8,dark)
    p.front(door,0,2.45,door+16,16,door,64,16,16,1.18,14)
    p.box(door,0,0,door+16,.7,2.5,dark)
    parts:shape(columnMesh,pierPaint,{door,0,0,scale={-1,1,1}})
    parts:shape(columnMesh,pierPaint,{door+16,0,0})
    parts:shape(canopy,{body=0x414a6a,side=0xac944a,
        slope=G.art(door-7,62,30,-14,10,1.08),lip=G.art(door-7,64,30,-2,10,1.1)},{door-7,0,0})
end

local function drawTrainerTower(p)
    local top,v=0x4c79a0,p.v
    p.bounds(1,111,3,61,25)
    p.box(1,0,3,111,25,61,steel)
    -- On a cliff foundation the base of the tower is rock. The
    -- upper window band stops before the painted entry canopy.
    for _,xs in ipairs({{1,43},{69,111}}) do
        local l,r=unpack(xs)
        p.front(l,.01,2.95,r,17,l+1,112,r-l-2,14,1.05)
        p.box(l,16.91,2.12,r,25,4,steel)
        p.front(l,17,2.06,r,25,l,102,r-l,8,1.10)
    end
    for _,l in ipairs({43.17,64.77}) do
        p.box(l,0,.24,l+4.06,22.17,5.2,dark)
        p.front(l,.02,.18,l+4.06,22.13,l,116,4.06,11.86,1.17)
    end
    p.box(46.91,0,.86,65.04,21.13,3.8,dark)
    p.front(46.91,1.7,.79,65.04,20.87,48.45,116,15.10,8.94,.89)
    p.box(46.72,.02,-.39,65.28,1.82,1.84,steel)
    p.box(42.8,20.89,-1.23,69.2,22,10.2,dark)
    for _,q in ipairs({{42.8,56,22,28.3},{56,69.2,28.3,22}}) do
        local l,r,a,c=unpack(q)
        p.skin(v(l,a,10.1),v(r,c,10.1),v(r,c,-1.24),v(l,a,-1.24),l,106,13,5,1.13)
        p.solid(v(l,a,-1.24),v(r,c,-1.24),v(r,c-1.6,-1.24),v(l,a-1.6,-1.24),steel)
    end
    p.tri(v(42.8,22,-1.2),v(56,28.3,-1.2),v(69.2,22,-1.2),46,115,56,109,66,115,1.03)
    p.box(.7,24,2.5,111.3,25.5,61.5,top)
    Rooftops.trainerTower(p,top,steel)
end

local function drawMuseum(p,steps)
    p.walls(2,174,11,72,34,2,70,172,26)
    p.box(.2,33,5,175.8,36,74,dark)
    p.roof(.2,175.8,5,21,36,39,1,55,174,13)
    p.front(.2,39,21,175.8,44,1,49,174,6)
    p.roof(.2,175.8,21,54,44,54,1,24,174,25)
    p.roof(.2,175.8,54,74,54,36,1,9,174,15)
    -- Close the ends along the two pitches, keeping the painted trim
    -- on the roof itself. The rear edge finishes flush with the eave.
    for _,x in ipairs({.2,175.8}) do
        local function panel(a,b,c,d)
            if x<p.w/2 then a,c=c,a end
            if d then p.solid(a,b,c,d,steel) else p.solidTri(a,b,c,steel) end
        end
        local v=p.v
        panel(v(x,36,5),v(x,39,21),v(x,36,21))
        panel(v(x,44,21),v(x,54,54),v(x,36,54),v(x,36,21))
        panel(v(x,54,54),v(x,36,74),v(x,36,54))
    end

    -- The pale inset is the top of the portico. Its front rim carries
    -- the crest, which overlaps the last two rows of the roof artwork.
    local front,landing=-steps.start,steps.landing
    local lintel,cap=landing+15,landing+24
    p.box(64,lintel,front,112,cap,11.1,dark)
    p.roof(64,112,front,11,cap+.05,cap+.05,64,74,48,19)
    p.front(64,lintel,front-.05,112,cap,64,93,48,9,1.14)
    p.box(83,lintel,front-1,93,cap+2,front,dark)
    p.front(83,lintel,front-1.05,93,cap+2,83,91,10,11,1.14)

    -- Return the four piers to the recessed wall. The arch heads step
    -- inward by one source pixel per course above the spring line.
    p.box(64,0,3,112,lintel,11.1,dark)
    local function course(offset,h,inset)
        local y=landing+offset
        local function pier(l,r)
            p.box(l,y,front,r,y+h,3,steel)
            p.front(l,y,front-.05,r,y+h,l,117-offset-h,r-l,h,1.14)
        end
        pier(64,70+inset)
        pier(76-inset,80+inset)
        pier(96-inset,100+inset)
        pier(106-inset,112)
    end
    course(0,12,0)
    for i=1,3 do course(11+i,1,i) end

    -- Only the span between the upright plinths descends.
    local side,t,run=steps.side,112+steps.start,steps.stride
    local l,r=64+side,112-side
    p.box(64,0,front,112,landing,3,white)
    for _,x in ipairs({64,r}) do
        p.box(x,0,-16,x+side,landing,front,steel)
        p.roof(x,x+side,-16,front,landing+.03,landing+.03,x,t,side,2)
        p.front(x,0,-16.03,x+side,landing,x,t+2,side,14-steps.start,1.12)
    end
    for i=0,steps.count-1 do
        local d,y=front-run*(i+1),landing-steps.rise*i
        p.box(l,0,d,r,y,d+run,dark)
        p.roof(l,r,d,d+run,y+.03,y+.03,l,t+run*i,r-l,2)
        p.front(l,y-steps.rise,d-.03,r,y,l,t+run*i+2,r-l,2,1.12)
    end
    for _,x in ipairs({10,25,41,56,113,129,145,160}) do
        p.box(x,0,9,x+4,33,12,white)
        p.front(x,0,8.93,x+4,33,x,72,4,24)
        p.box(x-.6,0,8.32,x+4.6,1.6,11,steel)
        p.box(x-.6,31.4,8.32,x+4.6,33,11,white)
    end
end

-- The painted diagonals at the ends of the eave include sky and shadow.
-- Fold the metal in section and carry the straight fascia around each end.
local windowFrame,doorFrame
local shells={}
local function drawRibbed(m,p,b)
    if not windowFrame then
        windowFrame=G.cutBox(22,9,2,{{1,1,9,7},{12,1,9,7}})
        doorFrame=G.cutBox(30,22,3,{{7,0,16,17}})
    end
    local w,v=p.w,p.v
    local ink,zinc,cream=0x414a6a,0x73a4bd,0xeedeb4
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    -- Clear clapboard between the left corner and the first opening.
    -- Keep its pitch around the returns without mirroring the entrance.
    p.bounds(2,w-2,5,39,22)
    if not shells[w] then
        shells[w]=G.extrude({{2,0},{w-2,0,"side"},{w-2,22},{w-12,27},
            {12,27},{2,22,"side"}},34)
    end
    parts:shape(shells[w],{body=0x7b7b83,side=cream},{0,0,-22})
    p.front(2,0,4.96,w-2,22,10,46,6,18,1.12)
    p.skin(v(w-2,22,39.04),v(2,22,39.04),v(2,0,39.04),v(w-2,0,39.04),10,46,6,18,.94)
    for _,x in ipairs({2,w-2}) do
        local a,c=39,5
        if x>2 then a,c=c,a end
        local X=x+(x==2 and -.04 or .04)
        p.skin(v(X,22,a),v(X,22,c),v(X,0,c),v(X,0,a),10,46,6,18)
    end
    for _,x in ipairs({2,w-8}) do
        p.box(x,0,3.8,x+6,21,5.1,ink)
        p.front(x,0,3.75,x+6,21,x,47,6,17,1.1)
    end
    for _,x in ipairs(b.bays) do
        parts:shape(windowFrame,{body=ink},{x+11,7,-4})
        for _,u in ipairs({x+1,x+12}) do
            p.front(u,8,3.6,u+9,15,u,49,9,7,1.18,14)
        end
        p.box(x,5.7,2.1,x+22,7,5,zinc)
        p.front(x,5.7,2.05,x+22,7,x,57,22,1,1.12)
    end
    if not b.blank then
        local x=p.door
        parts:shape(doorFrame,{body=ink,front=G.art(x-7,43,30,21,10,1.14)},
            {x+8,0,-3.5})
        p.front(x,0,3.1,x+16,17,x,48,16,16,1.17)
        p.box(x-1,0,.3,x+17,1,3.3,ink)
        p.box(x,1,.65,x+16,1.4,3.2,zinc)
    end
    -- The straight sheet spans eight ribs. Sample only the pale interval
    -- between painted creases so each raised seam reads once.
    p.roof(12,w-12,1,41,30,30,12,16,w-24,3)
    p.solid(v(12,27,1),v(w-12,27,1),v(w-12,27,41),v(12,27,41),ink)
    for d=5,40,5 do
        p.box(12,30,d,w-12,30.25,d+1,d==40 and 0x5a5a73 or zinc)
    end
    local function fold(x,y,X,Y,u)
        p.skin(v(x,y,41),v(X,Y,41),v(X,Y,1),v(x,y,1),u,16,X-x,24)
        p.solid(v(x,y-3,1),v(X,Y-3,1),v(X,Y-3,41),v(x,y-3,41),ink)
        local function trim(a,h,c,H,d)
            p.skin(v(a,h,d),v(c,H,d),v(c,H-3,d),v(a,h-3,d),12,40,8,3)
        end
        trim(x,y,X,Y,1)
        trim(X,Y,x,y,41)
    end
    fold(0,24,12,30,0)
    fold(w-12,30,w,24,w-12)
    p.front(12,27,1,w-12,30,12,40,w-24,3)
    p.skin(v(w-12,30,41),v(12,30,41),v(12,27,41),v(w-12,27,41),12,40,w-24,3)
    for _,x in ipairs({0,w}) do
        local a,c=41,1
        if x>0 then a,c=c,a end
        p.skin(v(x,24,a),v(x,24,c),v(x,21,c),v(x,21,a),12,40,8,3)
    end
end

local function drawGate(p,b)
    drawSlopedEnds(p,b.shoulder,math.floor((b.split-b.top)*1.3+2),gateRoof)
    p.front(p.door,0,1.96,p.door+16,16,p.door,31,16,16,1.14)
end

-- Sea Cottage. Carry the original gable courses up to the folded sheet.
-- A single siding sample would erase the vent and the yellow crossbeam.
local cottageShell,cottageFrame
local function drawSeaCottage(m,p,b)
    local depth=54
    if not cottageShell then
        cottageShell=G.extrude({{2,0,"base"},{78,0,"side"},{78,21},{56,32},
            {24,32},{2,21,"side"}},depth-6)
        cottageFrame=G.cutBox(26,21,3,{{5,0,16,18}})
    end
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local ink=0x414a6a
    p.bounds(2,78,4,depth-2,20)
    parts:shape(cottageShell,{body=0xbdb452,base=ink,side=0xffeec5,
        front=G.art(2,35,76,29,10,1.12)},{0,0,-(depth+2)/2})
    -- The solid foot wraps around the plain walls, clear of the door.
    p.box(1.9,0,4.1,78.1,2,depth-1.9,ink)
    for _,x in ipairs({8,64}) do
        p.box(x,0,3,x+8,22,4.1,ink)
        p.front(x,0,2.95,x+8,22,x,44,8,20,1.12)
    end
    parts:shape(cottageFrame,{body=ink,front=G.art(27,45,26,19,10,1.14)},
        {40,0,-2.75})
    p.front(32,0,2.5,48,18,32,48,16,16,1.17)
    p.box(31,0,.15,49,1,2.6,ink)
    p.box(32,1,.4,48,1.5,2.6,steel)
    p.box(34,23,3,46,30,4.1,ink)
    p.front(34,23,2.95,46,30,34,37,12,6,1.1)
    -- Only the last stripe runs unbroken beneath the painted chimney.
    Rooftops.slopedEnds(p,24,depth,{edge=23,top=35,start=1,cap=31,fascia=32})
    Rooftops.chimney(p,35,depth,parts)
end

local function blockRoof(p,b,height,depth)
    local W,v,top,cut=p.w,p.v,b.top,b.split
    if b.slopedEnds then
        -- Fold the striped ends down to the shared wall line. The first
        -- five rows at each outer corner contain the painted silhouette.
        drawSlopedEnds(p,12,depth,{front=3,wall=height,wallRow=cut,inset=1.7,
            edge=height+3,top=height+9,start=top,cap=top+5,fascia=cut-4})
        return
    end
    p.box(.5,height-1,1,W-.5,height+1.9,depth,dark)
    p.front(.5,height-1,.95,W-.5,height+2,1,cut-3,W-2,3)
    if b.levelRoof or b.code==0x044 or b.annex=="gateway" then
        -- Carry the striped sheet straight across the fascia without a ridge.
        if b.levelRoof then
            -- The upper half of the composite tiles is cliff artwork.
            -- Keep the painted rear rim at the back and repeat plain ribs
            -- from the second course to retain the original texel scale.
            local start,body=8,16
            local seam=1+(depth-1)*(cut-body-3)/(cut-top-3)
            p.roof(.5,W-.5,seam,depth,height+2,height+2,1,start,W-2,body-top)
            p.roof(.5,W-.5,1,seam,height+2,height+2,1,body,W-2,cut-body-3)
            return
        end
        p.roof(.5,W-.5,1,depth,height+2,height+2,1,top,W-2,cut-top-3)
        return
    end
    top=b.sheetTop or top
    local flat=b.flat or height>57 or b.code==0x2a2 or b.code==0x2bf or b.code==0x2d2
    local ridge=height+(flat and 5 or 12)
    local slope=flat and .19 or .39
    local ridgeD=depth*(1-slope)
    local cap=math.max(3,math.floor((cut-top)*slope))
    Rooftops.pitch(p,b,1,ridgeD,height+2,ridge,top+cap,cut-top-cap-3)
    Rooftops.pitch(p,b,ridgeD,depth,ridge,height+2,top,cap)
    if b.equipment then Rooftops.raise(p,b,height,depth) end
    for _,x in ipairs({.5,W-.5}) do
        local a,bx=x==.5 and depth or 1,x==.5 and 1 or depth
        local tip=v(x,ridge,ridgeD)
        p.tri(tip,v(x,height+2,bx),v(x,height+2,a),8,top+cap,2,cut-4,9,cut-5,.96)
    end
end

local function drawBlock(m,p,b)
    local W=p.w
    local low=b.d*16-1
    local top,cut=b.top,b.split
    local height=math.min(108,math.max(19,low-cut))
    local tall=height>57
    local depth=math.min(b.d*16-1,math.max(34,(cut-top)*1.3+2))
    local porch=b.entry
    -- An entrance can have its own projected canopy. End the porch at
    -- the underside of that assembly so its emblem is only drawn once.
    local canopyBase=b.code==0x2bc and 13 or nil
    local front=b.elevation and 9.43 or 3+(porch and not tall and math.min(7,porch.setback) or 0)
    if b.deckDepth then depth=b.deckDepth+front+2 end
    if b.back then depth=module("gatehouse").depth(b,height) end
    p.walls(1.7,W-1.7,front,depth-2,height,2,cut,W-4,low-cut,porch and porch.setback)
    if porch then
        local l,r=porch.l+.85,porch.r-.85
        local h=math.min(height-1.1,canopyBase or 31)
        p.box(l,0,2.44,r,h,front+.23,steel)
        p.front(l,.01,2.39,r,h,l,low-h,r-l,h,1.1)
        if not tall then
            p.roof(l,r,2.41,front+.14,h+.02,h+.02,l,low-h,r-l,2)
            for _,s in ipairs({l,r}) do
                local x=s==l and s-.03 or s+.03
                if s==l then
                    p.skin(p.v(x,h,front+.04),p.v(x,h,2.43),p.v(x,0,2.43),p.v(x,0,front+.04),l+1,low-h,2,h,.98)
                else
                    p.skin(p.v(x,h,2.43),p.v(x,h,front+.04),p.v(x,0,front+.04),p.v(x,0,2.43),r-3,low-h,2,h,.98)
                end
            end
        end
    end
    local roof=b.deck or b.elevation and Rooftops.deck or blockRoof
    if b.back then module("gatehouse").roof(m,p,b,height,depth)
    elseif b.deckDepth then p.box(0,height-1,.25,W,height-.15,depth-2,steel)
    elseif b.code==0x294 then module("storetop")(m,p,b,height,depth)
    else roof(p,b,height,depth) end
    -- Bring the door forward with a short threshold, retaining the exact
    -- sprite image used when the character enters and leaves the building.
    if not b.blank and b.code~=0x294 and b.code~=0x2bc then
        local a=p.door
        local doorHeight=math.min(16,height-1)
        p.front(a,0,1.8,a+16,doorHeight,a,low-16,16,16,1.14)
        p.box(a-.4,0,.15,a+16.4,.85,3,steel)
    end
    if b.tail then
        if b.code==0x29e then
            -- The two planters on the wide facade span two tiles,
            -- centred across three columns. The outer half tiles are lawn.
            local x,X=36,W-1
            if b.w==5 then x,X=40,72 end
            p.box(x,0,-5,X,6.95,3,0xbb7438)
            p.front(x,0,-5.05,X,7,x,64,X-x,7)
            p.roof(x,X,-5.05,3,7,7,x,57,X-x,7)
        else
            p.roof(1,W-1,-4,3,17,22,1,low-8,W-2,9)
            p.front(1,13,-4,W-1,17,1,low+1,W-2,5)
        end
    end
    if b.drawGate then b.drawGate(p,b) end
    if b.drawSides then b.drawSides(p,b,m) end
    if b.shopfronts then
        for _,x in ipairs({32,96}) do
            p.roof(x,x+16,-3.5,3,20,23,x,137,16,5)
            p.front(x,17,-3.5,x+16,20,x,141,16,3)
            p.front(x,0,1.8,x+16,16,x,143,16,16,1.14)
            p.box(x-.4,0,.15,x+16.4,.85,3,steel)
        end
    elseif b.code==0x2bc then
        -- Keep the four-star canopy and entrance clear of the horizontal
        -- courses. Their height follows each source window row.
        local scale=height/(low-cut)
        for t=96,208,16 do
            local y=(low-t)*scale
            p.box(7,y-4*scale,1,W-7,y,3.2,steel)
            p.front(7,y-4*scale,.95,W-7,y,7,t,W-14,4)
        end
        p.box(48,canopyBase,-2,96,26,3.1,steel)
        p.front(48,canopyBase,-2.05,96,26,48,205,48,18,1.16)
        p.roof(48,96,-2,3,26.05,26.05,48,206,48,3)
        p.front(56,0,1.67,88,canopyBase,56,223,32,16,1.15)
    elseif b.panes then
        -- A fixed storey height can send a moulding across the glass.
        -- Build each frame and its return from the actual pane bounds.
        local sx,sy=(W-3.4)/(W-4),height/(low-cut)
        for _,q in ipairs(b.panes) do
            local u,t,w,h=unpack(q)
            local l=1.7+(u-2)*sx
            local r,Y=l+w*sx,(low-t)*sy
            local y=Y-h*sy
            local entrance=not b.blank and r>p.door-.5 and l<p.door+16.5 and y<16.75
            if not entrance and Y<height-1.6 and y>2 then
                b.windows=(b.windows or 0)+1
                -- Narrow mullions have less than two pixels of trim.
                -- Meet halfway between neighboring panes, including the
                -- source crop. Keep the sill inside the same partition.
                local L,R=1.05,1.05
                for _,other in ipairs(b.panes) do
                    local a,b0,d,e=unpack(other)
                    if other~=q and b0<t+h and b0+e>t then
                        if a+d<=u then L=math.min(L,.5*(u-a-d)*sx) end
                        if a>=u+w then R=math.min(R,.5*(a-u-w)*sx) end
                    end
                end
                local left,right=math.min(.83,L),math.min(.83,R)
                local i,j=math.min(.8,left/sx),math.min(.8,right/sx)
                p.box(l-math.min(.92,L),y-.88,front-.78,r+math.min(.92,R),Y+.91,front+.15,dark)
                p.front(l-left,y-.78,front-.83,r+right,Y+.83,u-i,t-.8,w+i+j,h+1.6,1.14,14)
                p.box(l-L,y-1.69,front-1.69,r+R,y-.75,front+.13,steel)
                left,right=math.min(1.02,L),math.min(1.02,R)
                i,j=math.min(1,left/sx),math.min(1,right/sx)
                p.front(l-left,y-1.67,front-1.73,r+right,y-.78,u-i,t+h+1,w+i+j,.98,1.11)
            end
        end
    end
end

function B.doorHeight() return 1 end
B.extend=Annex.extend
function B.draw(m,b)
    if b.copyFrom then
        local row=b.copyFrom
        local bay={x=b.x,z=row.z,w=b.w,d=row.d,doorX=b.doorX,blank=true,support=b.support}
        module("terraces")(m,builder(m,bay,row),bay)
        b.envelope=bay.envelope
        return
    end
    local p=builder(m,b)
    if b.landmark=="tower" then return module("tower")(m,p,b) end
    if Annex.draw(p,b) then return end
    if b.structure then b.structure(p,b)
    elseif b.landmark then module("cinnabar")[b.landmark](m,p,b)
    elseif b.arcade then module("arcade")(m,p,b)
    elseif b.terrace then module("terraces")(m,p,b)
    elseif b.type==home then drawHome(p)
    elseif b.type==lab then drawLab(p)
    elseif b.type==centre or b.type==mart then drawShop(p)
    elseif b.type==cottage then drawCottage(p,b)
    elseif b.type==gym then drawGym(p,m,b)
    elseif b.sideDoors then module("checkpoint")(m,p,b)
    elseif b.shoulder then drawGate(p,b)
    elseif b.chimney then drawSeaCottage(m,p,b)
    elseif b.ribbed then drawRibbed(m,p,b)
    elseif b.code==0x2b3 then drawMuseum(p,b.approach)
    elseif b.code==0x2cc then drawTrainerTower(p)
    else drawBlock(m,p,b) end
end

-- Build real party walls for neighboring footprints. Use the actual
-- modeled wall extents, which can be several pixels inside a corner.
-- An offset junction only occupies the interval the two walls share.
function B.join(m,list,g)
    for _,a in ipairs(list) do
        if g and g.checkpoint then g.checkpoint(g) end
        local l=a.envelope
        if l and a.neighbors then
            for _,b in ipairs(a.neighbors) do
                local r=b.envelope
                if r then
                    local z=math.max(l.rear,r.rear)
                    local f=math.min(l.front,r.front)
                    local h=math.min(l.height,r.height)
                    local base=math.min(l.base or 0,r.base or 0)
                    if f>z+.05 and h-base>.3 then
                        local x=b.x
                        local left,right=l.right-.018,r.left+.018
                        m:box({left,base,z},{right,h-.029,f-.015},0x646e81)
                        m:box({left-.035,base,z},{right+.035,base+.174,f+.093},0x51596b)
                        m:box({x-.077,base+.117,z},{x+.077,h-.067,f+.045},0x94a2af)
                        m:box({x-.05,base+.174,f+.045},{x+.05,h-.09,f+.069},0xb7c4c6)
                        m:box({left,h-.084,z},{right,h+.04,f+.067},0x465269)
                        m:box({left-.03,base+.001,f+.069},{right+.03,base+.045,f+.19},0x777e89)
                    end
                end
            end
        end
    end
end
return B
