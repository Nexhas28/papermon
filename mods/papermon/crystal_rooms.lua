-- Project the authored floor at one source row per pixel in the 3D camera.
-- All sorting stays in source pixels, including partially walkable cutouts.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local Fixtures,Mask=module("crystal_fixtures"),module("crystal_mask")
local Rooms={}
local function ground(px) return px/Mesh.indoorDepth end

local function append(dest,source)
    local n=#dest.vertices
    for i,v in ipairs(source.vertices) do dest.vertices[n+i]=v end
    local offset=#dest.indices
    for i,index in ipairs(source.indices) do dest.indices[offset+i]=n+index end
end

local function classify(g,o,claimed)
    if type(o)~="table" or type(o.x)~="number" or type(o.z)~="number"
        or type(o.w)~="number" or type(o.h)~="number" or o.w<=0 or o.h<=0 then return end
    if o.x<0 or o.z<0 or o.x+o.w>g.w or o.z+o.h>g.h then return end
    local entrance=false
    for z=o.z,o.z+o.h-1 do
        for x=o.x,o.x+o.w-1 do
            if claimed[z*g.w+x] then return end
            if g:warp(x,z) then
                -- These four pieces include the landing itself. Draw them
                -- behind the actor even while walking through the portal.
                if o.key~="wood_stairs" and o.key~="centre_stairs" and o.key~="link_display"
                    and o.key~="time_capsule" then return end
                entrance=true
            end
        end
    end
    return entrance
end

-- These stand alone on the floor. Everything painted around them is floor.
local freestandingNames={"plant","statue","chair","seat","stool","table","desk","bin","tree",
    "lab_pc","workstation","lab_counter"}
local function freestanding(key)
    if not key then return false end
    for i=1,#freestandingNames do
        if key:find(freestandingNames[i],1,true) then return true end
    end
    return false
end

local function collect(g,matches,image)
    local claimed,props={},{}
    for _,o in ipairs(matches) do
        local entrance=classify(g,o,claimed)
        if entrance~=nil then
            local prop=Fixtures.build(image,o)
            if prop then
                prop.entrance,prop.mask.clear=entrance,
                    o.floor=="clear" or o.floor=="beside" or o.floor~="keep" and freestanding(o.key)
                prop.mask.counter=o.key=="pokecom_counter" or o.key=="mobile_link"
                prop.mask.beside=o.floor=="beside"
                prop.mask.hung,prop.mask.open=o.floor=="wall",o.floor=="open"
                if type(o.floor)=="table" then prop.mask.fill={o.x*16+o.floor[1],o.z*16+o.floor[2],o.z+(o.floor[3] or 0)} end
                prop.stage=o.key=="dance_stage"
                prop.mask.rug=o.key=="roulette_table"
                -- The mansion aisle and the office have different carpets.
                if o.key=="mansion_desk" then prop.mask.floorTile=17 end
                prop.order=#props+1
                props[prop.order]=prop
                for z=o.z,o.z+o.h-1 do
                    for x=o.x,o.x+o.w-1 do claimed[z*g.w+x]=prop.mask end
                end
            end
        end
    end
    table.sort(props,function(a,b)
        if a.footPx==b.footPx then return a.order<b.order end
        return a.footPx<b.footPx
    end)
    return claimed,props
end

local function solid(c)
    return c and not (c.walkable or c.water or c.warp or c.stair or c.door or c.caveExit or c.ice)
end

-- Fixtures can cover the entire first row. Prefer an unbroken wall tile
-- over a neighbouring appliance, then the longest visible band of trim.
-- "standing" holds the lift of each column whose wall is one cell deep.
local function northWall(g,claimed,standing,covered)
    local wall={}
    for x=0,g.w-1 do
        if standing[x] then
            local c=g:cell(x,0)
            local mask=claimed[x]
            local band=mask and math.min(mask.y,16) or 16
            local tiles=c.tiles
            local plain=tiles and tiles[1]==tiles[2] and tiles[1]==tiles[3] and tiles[1]==tiles[4]
            wall[x]={source=x,band=covered[x] and 0 or band,
                plain=plain and not (covered[x] or c.door or c.stair)}
        end
    end
    local donors={}
    for x=0,g.w-1 do
        if wall[x] then
            local best,score=wall[x],-math.huge
            if claimed[x] or covered[x] then
                for i=0,g.w-1 do
                    local candidate=wall[i]
                    if candidate and candidate.band>0 then
                        local quality=candidate.band-math.abs(i-x)*.5
                        if candidate.plain then quality=quality+16 end
                        if candidate.band>=8 and i==x then quality=quality+10 end
                        if quality>score then best,score=candidate,quality end
                    end
                end
            end
            donors[x]=best
        end
    end
    return donors
end

-- A mounted sign may be shallower than the wall itself. Bring its
-- back just in front of the wall, keeping each projected source row
-- (depth*cos - lift*sin) and the near edge of a deep machine fixed.
local function fitWall(mesh,row)
    local back,front=math.huge,-math.huge
    local face=ground(row)+.001
    for _,v in ipairs(mesh.vertices) do
        back,front=math.min(back,v[3]),math.max(front,v[3])
    end
    if back>=face then return end
    local slope=Mesh.indoorDepth/Mesh.indoorRise
    local scale=front>face+.25 and (front-face)/(front-back) or 1
    for _,v in ipairs(mesh.vertices) do
        local depth=face+(v[3]-back)*scale
        v[2],v[3]=v[2]+(depth-v[3])*slope,depth
        -- The normal follows the inverse transpose of the shear.
        local nz=(v[8]+(1-scale)*slope*v[7])/scale
        local len=math.sqrt(v[6]^2+v[7]^2+nz^2)
        v[6],v[7],v[8]=v[6]/len,v[7]/len,nz/len
    end
end

-- Fold the painted rows of a back wall one cell deep over its top.
local function fold(p,lift,band,left,right)
    local h=lift/Mesh.indoorRise
    local back,front=ground(lift),ground(16)
    -- Use a neutral edge sample if every column is completely covered.
    local u,w=0,16
    if band==0 then u,w,band=.5,0,1 end
    p:top(0,16,back,front,h,u,0,w,math.min(band,16-lift),1)
    local row=16-lift
    while row<16 do
        local count=math.min(band-row%band,16-row)
        p:front(0,16,(16-row-count)/Mesh.indoorRise,(16-row)/Mesh.indoorRise,front,u,row%band,w,count,1)
        row=row+count
    end
    local function endCap(x,a,b)
        p:plane(p:pt(x,h,a),p:pt(x,h,b),p:pt(x,0,b),p:pt(x,0,a),x==0 and 0 or 15,0,1,band,.86)
    end
    if left then endCap(0,back,front) end
    if right then endCap(16,front,back) end
    p:top(0,16,0,back,0,u,0,w,math.min(band,lift),1)
end

-- Name every solid cell. Blank space reached from the edge of the map stays
-- on the floor. A pocket enclosed by walls, or by the outline of a cabin
-- block, is the top of that wall.
local function survey(g,claimed)
    local walls,lows,blank={},{},{}
    local w=g.w
    local hut=false
    for i=0,w*g.h-1 do hut=hut or Mask.hut(g.tilesetId,g:cell(i%w,math.floor(i/w))) end
    for z=0,g.h-1 do
        for x=0,w-1 do
            local c,key=g:cell(x,z),z*w+x
            if solid(c) then
                local kind,ends,part,roof=Mask.solid(g.tilesetId,c,z==0,hut)
                local cell=kind.rows and {x=x,z=z,kind=kind,ends=ends,roof=roof,
                    t=0,b=16,l=0,r=16,sx=x,sz=z}
                if claimed[key] then
                    -- A strip of counter can run on beside a machine.
                    if part and part[4] then
                        cell.t,cell.b,cell.l,cell.r=part[2],part[3],part[4],part[5]
                        lows[key]=cell
                    end
                elseif kind.name=="void" then blank[key]=true
                elseif cell and part and kind.name~="hut" then
                    cell.t,cell.b,cell.l,cell.r=part[2] or 0,part[3] or 16,part[4] or 0,part[5] or 16
                    cell.mixed=cell.t>0
                    lows[key]=cell
                elseif cell and (kind.name=="wall" or kind.name=="screen" or kind.name=="hut") then walls[key]=cell
                elseif cell then lows[key]=cell end
            end
        end
    end
    -- Flood each pocket of blank cells once.
    local dirs={{1,0},{-1,0},{0,1},{0,-1}}
    local seen={}
    for z=0,g.h-1 do
        for x=0,w-1 do
            if blank[z*w+x] and not seen[z*w+x] then
                local pocket,open,roof,cap={{x,z}},false,false,nil
                seen[z*w+x]=true
                local i=1
                while pocket[i] do
                    local u,v=pocket[i][1],pocket[i][2]
                    open=open or u==0 or v==0 or u==w-1 or v==g.h-1
                    for di=1,4 do
                        local d=dirs[di]
                        local a,b=u+d[1],v+d[2]
                        if a>=0 and b>=0 and a<w and b<g.h then
                            local key=b*w+a
                            if blank[key] and not seen[key] then
                                seen[key]=true
                                pocket[#pocket+1]={a,b}
                            elseif walls[key] then
                                cap=cap or walls[key].kind
                                roof=roof or walls[key].roof
                            end
                        end
                    end
                    i=i+1
                end
                if cap and (roof or not open) then
                    for pi=1,#pocket do
                        local q=pocket[pi]
                        walls[q[2]*w+q[1]]={x=q[1],z=q[2],kind=cap,ends=false,t=0,b=16,l=0,r=16,sx=q[1],sz=q[2]}
                    end
                end
            end
        end
    end
    return walls,lows
end

-- Doors, stairs in the back wall, and the wall hidden by a fixture or a
-- counter take the plane of the wall on either side.
local function fillWalls(g,claimed,walls,lows)
    local covered={}
    local function opening(x,z)
        local c,south=g:cell(x,z),g:cell(x,z+1)
        return not claimed[z*g.w+x] and (Mask.door(g.tilesetId,c) or z==0 and c.stair) and south and south.walkable
    end
    local function hidden(x,z)
        local key=z*g.w+x
        return claimed[key] and solid(g:cell(x,z)) or lows[key] and (z==0 or lows[key].mixed)
    end
    for z=0,g.h-1 do
        local x=0
        while x<g.w do
            local first=x
            if walls[z*g.w+x] or not (opening(x,z) or hidden(x,z)) then x=x+1
            else
                repeat x=x+1 until x==g.w or walls[z*g.w+x] or not (opening(x,z) or hidden(x,z))
                local left,right=walls[z*g.w+first-1],walls[z*g.w+x]
                if first==0 then left=nil end
                if x==g.w then right=nil end
                local function face(q) return q and q.ends and q end
                left,right=face(left),face(right)
                local donor=left or right
                -- An inner wall must continue on both sides of the gap,
                -- unless the art itself shows wall above the fixture.
                for i=first,x-1 do
                    local k=z*g.w+i
                    local open=not claimed[k] and not lows[k]
                    local blend=lows[k] and lows[k].mixed
                    -- Keep the wall band of a mixed tile when its desk
                    -- has moved from the generic fold to a fixture.
                    if claimed[k] and claimed[k].y>z*16 then
                        local _,_,part=Mask.solid(g.tilesetId,g:cell(i,z),z==0)
                        blend=part and (part[2] or 0)>0
                    end
                    local above=walls[k-g.w]
                    -- Bare wall shows beside a wide machine that ends inside this cell.
                    local m=claimed[k]
                    local row=m and z*16+15-m.y
                    local part=m and m.beside and not (Mask.contains(m,i*16-m.x,row) and Mask.contains(m,i*16+15-m.x,row))
                    -- A window is part of the wall that rises behind it.
                    if claimed[k] and claimed[k].hung and above and not donor then
                        walls[k]={x=i,z=z,kind=above.kind,ends=true,t=0,b=16,l=0,r=16,sx=i,sz=z,filled=true}
                    elseif donor and (claimed[k] and claimed[k].hung or z==0 or blend or open or left and right and x-first<=6) then
                        walls[k]={x=i,z=z,kind=donor.kind,ends=true,t=0,b=16,l=0,r=16,
                            sx=(open or part) and i or donor.sx,sz=z,filled=not open}
                        if z==0 and lows[k] then covered[i]=true end
                    elseif z==0 and claimed[k] and not claimed[k].open then
                        walls[k]={x=i,z=z,kind={name="wall",rows=13},ends=true,t=0,b=16,l=0,r=16,sx=i,sz=z}
                    end
                end
            end
        end
    end
    return covered
end

-- Join each column of cells of one kind into a single solid. The painted
-- rows above its face are the top, moved back by the lift they gained.
local function columns(g,cells,behind,claimed)
    local out={}
    -- An arm of a counter keeps its top level where it leaves the main
    -- counter, and again where it reaches the next one.
    local function meet(s)
        local rows=s.kind.rows
        local upper=s.z>0 and cells[(s.z-1)*g.w+s.x]
        if upper and s.first==s.z*16 and upper.kind==s.kind and upper.b==16 and upper.l==0 and upper.r==16 then
            s.first=s.first-rows
            local link={x=s.x,z=s.z-1,sx=s.x,sz=s.z-1,solid=s}
            table.insert(s.cells,1,link)
            upper.link=link
        end
        local key=math.floor(s.foot/16)*g.w+s.x
        local mask,lower=claimed[key],cells[key]
        local counter=mask and mask.counter
        if not mask and lower then
            counter=lower.kind==s.kind and lower.t==0 and lower.l==0 and lower.r==16
        end
        if counter then s.art,s.foot=s.foot,s.foot+rows end
    end
    for x=0,g.w-1 do
        local list,last={},nil
        for z=0,g.h-1 do
            local cell=cells[z*g.w+x]
            if cell then
                local joined=last and last.z==z-1 and last.kind==cell.kind and last.l==cell.l and last.r==cell.r
                    and last.b==16 and cell.t==0 and not (last.ends and not (cell.ends and cell.kind.rows>16))
                local s=joined and list[#list]
                if not s then
                    s={x=x,l=cell.l,r=cell.r,first=z*16+cell.t,z=z,kind=cell.kind,cells={}}
                    list[#list+1]=s
                end
                s.cells[#s.cells+1],cell.solid=cell,s
                s.foot=z*16+cell.b
            end
            last=cell
        end
        for _,s in ipairs(list) do
            local rows=s.kind.rows
            if s.z==0 then
                -- A back wall keeps three rows of rim. Whatever leans on it
                -- starts at its face.
                if not behind then rows=math.min(rows,s.foot-3)
                elseif behind[x] then s.first=math.max(s.first,16-math.min(rows,16)) end
            end
            if claimed and s.r-s.l<16 and s.kind.name=="counter" then meet(s) end
            s.lift=math.min(rows,s.foot-s.first)
        end
        out[x]=list
    end
    return out
end

-- The parts of [a,b] that no equally tall neighbour closes.
local function exposed(a,b,neighbours,lift,left,right)
    local gaps={{a,b}}
    if not neighbours or #neighbours==0 then return gaps end
    for ni=1,#neighbours do
        local s=neighbours[ni]
        if s.lift>=lift and (left and s.r==16 or right and s.l==0) then
            local A,B=s.first+s.lift,s.foot
            local rest={}
            for gi=1,#gaps do
                local q=gaps[gi]
                if B<=q[1] or A>=q[2] then rest[#rest+1]=q
                else
                    if A>q[1] then rest[#rest+1]={q[1],A} end
                    if B<q[2] then rest[#rest+1]={B,q[2]} end
                end
            end
            gaps=rest
        end
    end
    return gaps
end

local function raise(mesh,cell,all)
    local s=cell.solid
    local p=Parts.at(mesh,nil,cell.x,0,cell.sx,cell.sz)
    local top,l,r=cell.z*16,s.l,s.r
    local h=s.lift/Mesh.indoorRise
    local from,to=math.max(top,s.first),math.min(top+16,s.art or s.foot)
    local edge=s.foot-s.lift
    local split=math.max(from,math.min(to,edge))
    if split>from then
        p:top(l,r,ground(from+s.lift),ground(split+s.lift),h,l,from-top,r-l,split-from,1)
        local face=s.cells[#s.cells]
        local q=Parts.at(mesh,nil,cell.x,0,face.sx,face.sz)
        local foot=s.art or s.foot
        local rows=math.min(s.lift,foot-face.z*16)
        local function side(x,u,neighbours,left)
            for _,gap in ipairs(exposed(from+s.lift,split+s.lift,neighbours,s.lift,left,not left)) do
                local a,b=ground(gap[1]),ground(gap[2])
                if not left then a,b=b,a end
                q:plane(q:pt(x,h,a),q:pt(x,h,b),q:pt(x,0,b),q:pt(x,0,a),u,foot-face.z*16-rows,1,rows,.86)
            end
        end
        side(l,l,l==0 and all[cell.x-1],true)
        side(r,r-1,r==16 and all[cell.x+1],false)
    end
    if to>split then
        p:front(l,r,(s.foot-to)/Mesh.indoorRise,(s.foot-split)/Mesh.indoorRise,ground(s.foot),
            l,split-top,r-l,to-split,1)
    end
end

local function floorCell(base,g,x,z,claimed,swatch,clean,standing,donors,raised)
    local key=z*g.w+x
    local mask=claimed[key]
    if z==0 and donors[x] then
        local donor=donors[x]
        fold(Parts.at(base,nil,x,0,donor.source,0),standing[x],donor.band,not donors[x-1],not donors[x+1])
        return
    end
    local p=Parts.at(base,nil,x,ground(z),x,z)
    -- The roulette table sits on a red rug. Extend the clean stripe just
    -- above the bottom border through the printed shadow and the pedestal.
    if mask and mask.rug then
        local y=mask.y-z*16
        if y>0 then
            p:top(0,16,0,ground(y),0,0,0,16,y,1)
            p:top(0,16,ground(y),ground(y+1),0,0,y+39,16,1,1)
            p:top(0,16,ground(y+1),ground(y+2),0,0,y+38,16,1,1)
        end
        local stop=math.min(16,y+38)
        p:top(0,16,ground(math.max(0,y+2)),ground(stop),0,0,y+37,16,1,1)
        if stop<16 then p:top(0,16,ground(stop),ground(16),0,0,stop,16,16-stop,1) end
        return
    end
    local floor,first,last,left,right=clean(x,z)
    local cell=raised[key]
    if cell and not mask then
        -- Only the strip behind the top could ever show.
        local s=cell.solid
        if z*16>=s.first+s.lift and s.l==0 and s.r==16 then return end
        -- Between two walls there is no floor to show.
        local donor=not raised[key-g.w] and swatch(x,z)
        -- The floor beside a narrow counter keeps its art, minus the shade.
        local function beside(l,r)
            if l>=r then return end
            local a,b=floor and first or 0,floor and last or 0
            if b>a then p:top(l,r,ground(a),ground(b),0,16*(floor.x-x)+l,16*(floor.z-z)+a,r-l,b-a,1) end
            if a>0 then p:top(l,r,0,ground(a),0,l,0,r-l,a,1) end
            if b<16 then p:top(l,r,ground(b),ground(16),0,l,b,r-l,16-b,1) end
        end
        beside(0,s.l);beside(s.r,16)
        donor=donor or {x=x,z=z}
        p:top(s.l,s.r,0,ground(16),0,16*(donor.x-x)+s.l,16*(donor.z-z),s.r-s.l,16,1)
        return
    end
    if mask or floor then
        local donor=floor or swatch(x,z)
        local function band(l,t,r,b,source)
            if t>=b or l>=r then return end
            local u,v=l,t
            if source then u,v=l+16*(source.x-x),t+16*(source.z-z) end
            p:top(l,r,ground(t),ground(b),0,u,v,r-l,b-t,1)
        end
        -- One clean pixel of the surrounding pattern, under the cutout only.
        if mask and mask.fill and z>=mask.fill[3] then
            local l,r=math.max(0,mask.x-x*16),math.min(16,mask.x+mask.w-x*16)
            local t,b=math.max(0,mask.y-z*16),math.min(16,mask.y+mask.h-z*16)
            band(0,0,16,t);band(0,b,16,16);band(0,t,l,b);band(r,t,16,b)
            p:top(l,r,ground(t),ground(b),0,mask.fill[1]-x*16+.5,mask.fill[2]-z*16+.5,0,0,1)
            return
        end
        -- A potted plant or a statue brings its own background colours.
        if mask and mask.clear and donor then band(0,0,16,16,donor);return end
        local function paint(l,t,r,b,foreground)
            if foreground then band(l,t,r,b,donor)
            elseif floor then
                band(l,t,r,math.min(first,b))
                local top,bottom=math.max(first,t),math.min(last,b)
                band(l,top,math.min(left,r),bottom)
                band(math.max(left,l),top,math.min(right,r),bottom,floor)
                band(math.max(right,l),top,r,bottom)
                band(l,math.max(last,t),r,b)
            else band(l,t,r,b) end
        end
        if mask then Mask.partition(mask,x,z,paint) else paint(0,0,16,16) end
        return
    end
    p:top(0,16,0,ground(16),0,0,0,16,16,1)
end

-- Thin exposed edges below the painted floor. No raised rim across
-- entrances, including side exits from gates and unmarked warp tiles.
local function trim(base,g,claimed,swatch)
    local p=Parts.at(base,nil,0,0)
    local gw,gh=g.w,g.h
    local w,h=gw*16,gh*16
    local lastRow=(gh-1)*gw
    for x=0,gw-1 do
        -- The legs of a chair on the last row are not part of the floor.
        local donor=claimed[lastRow+x] and swatch(x,gh-1)
        local dx,dz=donor and donor.x or x,donor and donor.z or gh-1
        p:front(x*16,x*16+16,-3,0,ground(h),dx*16,dz*16+15,16,1,.65)
    end
    local ghGround=ground(h)
    p:plane(p:pt(0,0,0),p:pt(0,0,ghGround),p:pt(0,-3,ghGround),p:pt(0,-3,0),0,0,1,h,.62)
    p:plane(p:pt(w,0,ghGround),p:pt(w,0,0),p:pt(w,-3,0),p:pt(w,-3,ghGround),w-1,0,1,h,.62)
end

function Rooms.build(g,matches)
    local image=g.image or {getDimensions=function() return g.w*16,g.h*16 end}
    local base,front=Mesh.new(image),Mesh.new(image)
    local claimed,props=collect(g,matches or {},image)
    local swatch,clean=Mask.swatches(g,claimed)
    if #props>0 and not swatch(0,0) then claimed,props={},{} end
    local walls,lows=survey(g,claimed)
    local covered=fillWalls(g,claimed,walls,lows)
    local tall,low=columns(g,walls),columns(g,lows,walls,claimed)
    local standing,raised={},{}
    for x=0,g.w-1 do
        local s=tall[x][1]
        if s and s.z==0 and #s.cells==1 then standing[x]=s.lift end
    end
    local wall=northWall(g,claimed,standing,covered)
    for key,cell in pairs(walls) do raised[key]=cell end
    for key,cell in pairs(lows) do raised[key]=raised[key] or cell end
    for z=0,g.h-1 do
        for x=0,g.w-1 do floorCell(base,g,x,z,claimed,swatch,clean,standing,wall,raised) end
    end
    trim(base,g,claimed,swatch)
    -- Actors pass each row of an inner wall separately, so someone beside it
    -- stands in front of the rows they have walked past.
    local ranges={}
    local function close(foot)
        local stop=#front.indices
        local last=ranges[#ranges]
        if stop==(last and last.endIndex or 0) then return end
        if last and last.footPx==foot then last[2],last.endIndex=stop,stop
        else ranges[#ranges+1]={foot,stop,footPx=foot,endIndex=stop} end
    end
    local function rowsTo(z)
        for x=0,g.w-1 do
            local cell=walls[z*g.w+x]
            if cell and not (z==0 and standing[x]) then raise(front,cell,tall) end
            cell=lows[z*g.w+x]
            if cell then
                raise(front,cell,low)
                if cell.link then raise(front,cell.link,low) end
            end
        end
        close((z+1)*16)
    end
    local z,stage=0,nil
    for _,prop in ipairs(props) do
        while z<g.h and (z+1)*16<=prop.footPx do rowsTo(z);z=z+1 end
        local m=prop.mask
        local row
        for v=math.floor(m.y/16),math.ceil((m.y+m.h)/16)-1 do
            for x=math.floor(m.x/16),math.ceil((m.x+m.w)/16)-1 do
                if v==0 and wall[x] or walls[v*g.w+x] then row=v+1 end
            end
        end
        if row and m.y<row*16 then fitWall(prop.mesh,row) end
        -- Dancers and the player stand on the boards. The whole stage
        -- belongs behind the actors, including the two stair openings.
        if prop.stage then stage=m end
        if prop.entrance or prop.stage then append(base,prop.mesh)
        else
            append(front,prop.mesh)
            close(prop.footPx)
        end
    end
    while z<g.h do rowsTo(z);z=z+1 end
    local function stageLift(x,foot)
        if x<stage.x or x>=stage.x+stage.w or foot<stage.y then return 0 end
        local remaining=stage.y+stage.h-foot
        return math.max(0,math.min(4,remaining/2))/Mesh.indoorRise
    end
    return {base=base,front=front,ranges=ranges,ground=ground,edge="indoor",lift=stage and stageLift,
        camera=g.w<=12 and g.h<=12 and "room" or "follow"}
end
return Rooms
