-- The plant draws its entire wall plan two rows north of the supports.
-- This includes the turns and the long sides, even across walking tiles.
local _,module=...
local Mesh,G=module("mesh"),module("geometry")
local Plant={pair="building__rom_082d4e9c"}

-- A two-cell rise in the field projection keeps the lid registered with
-- the painted floor plan. Use one height through every branch of a junction.
local height=2*Mesh.indoorDepth/Mesh.indoorRise
local skin={{0x28d},{0x295}}

-- The box straddles the two wall courses. Fold its first three rows
-- onto the lid, then step back into the narrow border around the door.
local pitch=height/2
local housing=G.cutBox(12,11*pitch,3,{{2,2*pitch,8,8*pitch,.65}})
local enamel={body=0x7b7b8c,base=0x52526b,back=false,top=G.art(2,10,12,3,21,1.06),
    front=G.art(2,13,12,11,21,1.09),reveal=0xa59ca5,inset=0xc5c594}
local door=G.panel(6,6*pitch,.75,.32,.13,1)
local cover={body=0xc5c594,edge=0xe6dec5,back=false,front=G.art(5,15,5,6,21,1.09)}
local latch=G.cutBox(1,2*pitch,.85,{})
local handle={body=0x52526b,top=0x7b7b8c,back=false,front=G.art(10,17,1,2,21,1.09)}
local function powerBox(p)
    -- Sample only the clean part of the cream door. Its last column
    -- contains the latch, now carried by the separate projecting handle.
    -- The front is three pixels nearer the camera than the wall. Lift
    -- the mount by the same projected distance to clear the baseboard.
    p:shape(housing,enamel,{8,11*pitch,1.5})
    p:shape(door,cover,{8,14*pitch,2.725})
    p:shape(latch,handle,{10.5,16*pitch,3.525})
end

local function lid(id)
    if id>=0x283 and id<=0x287 or id==0x2b4 then return "rear" end
    if id==0x28b or id==0x28f or id==0x2bc then return "post" end
    if id==0x281 or id==0x282 or id==0x289 or id==0x28a or id==0x290 or id==0x293 or id==0x297
        or id==0x298 or id>=0x2a0 and id<=0x2a7 or id==0x2b1 or id==0x2b8 or id==0x2bf
        or id==0x2c7 or id==0x2cf then return "full" end
end

local function profile(cap,id,kind,l,r,z)
    local t=z+2
    if kind=="rear" then
        -- Eight rows of empty border, then a shallow lid. The outer
        -- half of each end panel projects to the front of the post.
        if id==0x284 then cap(l,l+.5,t,1,z+.5,1);l=l+.5 end
        if id==0x286 then cap(r-.5,r,t,1,z+.5,1);r=r-.5 end
        local depth=id>=0x284 and id<=0x286 and .5 or 1
        cap(l,r,t,depth,z+.5,depth)
    elseif kind=="post" then
        -- The rear lid has already taken the first eight rows.
        cap(l,r,t,1,z+.5,.5)
    else
        cap(l,r,t,1,z,1)
    end
end

local function draw(m,g,panels,plan,last,u,v)
    local function face(x,z,X,Z,s,t)
        local width=math.abs(X-x)+math.abs(Z-z)
        m:quad({x,height,z},{X,height,Z},{X,0,Z},{x,0,z},s,t,width,2,1.09,nil,Mesh.wallArt)
    end
    for _,p in ipairs(panels) do
        local l,r,t,f=p.left,p.right,p.back,p.front
        m:quad({l,height,t},{r,height,t},{r,height,f},{l,height,f},l,p.row,r-l,p.rows,1.06,nil,Mesh.wallArt)
        -- Only expose the difference between adjacent depths. The posts
        -- on the north wall stand half a tile proud of the braced panels.
        local function side(x,dx)
            local nextPanel=plan[g.key(x+(dx<0 and -.5 or 0),t)]
            local start=nextPanel and nextPanel.front or t
            if start>=f then return end
            if dx<0 then face(x,start,x,f,u,v) else face(x,f,x,start,u,v) end
            g:contact(x,(start+f)/2,.6,f-start+.28,.42)
        end
        side(l,-1)
        side(r,1)
        for x=l,r-.5,.5 do
            if not plan[g.key(x,t-1)] then face(x+.5,t,x,t,u,v) end
        end
        local southOpen=false
        for x=l,r-.5,.5 do
            if not plan[g.key(x,t+1)] then
                southOpen=true
                -- Preserve the diagonal braces and end trim. Expose a clean
                -- striped wall behind any fixture lifted from these courses.
                local cellX=math.floor(x)
                local foot=g:at(cellX,t)
                local box=foot and foot.object and foot.object.key=="power_box"
                if box or f==last or (foot and (foot.stamp=="console" or g.panel[g.key(cellX,t)] or foot.mid==0x2e0)) then
                    face(x,f,x+.5,f,u,v)
                else
                    face(x,f,x+.5,f,x,p.row+p.rows)
                end
                if box and not foot.object.drawn then
                    powerBox(module("parts").at(m,g,cellX,f,cellX,t-1))
                    foot.object.drawn=true
                end
            end
        end
        if southOpen then g:contact((l+r)/2,f,r-l+.24,.78,.39) end
    end
end

function Plant.plan(m,g,paint,plain)
    local u,v=g:motif(g.primary,skin)
    if not u then return end
    local last=(g.layout.trueHeight or g.layout.height)-1
    local panels,plan={},{}
    local floor=plain[0x29f] or plain.base
    local function cap(l,r,t,depth,row,rows)
        local p={left=l,right=r,back=t,front=t+depth,row=row,rows=rows}
        panels[#panels+1]=p
        for i=l,r-.5,.5 do plan[g.key(i,t)]=p end
    end
    local function fold(x,z,c,kind)
        local t=z+2
        local a,b=g:at(x,z+1),g:at(x,t)
        if not a or not b or a.void or b.void or a.coll~=7 or b.coll~=7 or a.pair~=c.pair or b.pair~=c.pair then return end
        local l,r=x+c.extent.l/16,x+c.extent.r/16
        profile(cap,c.mid,kind,l,r,z)
        -- Only the support row is occupied. A return can already occupy
        -- the source of a later panel, including at a three-way joint.
        for j=z,t-1 do
            local tile=g:at(x,j)
            if not tile.wall then
                tile.wallOwner=t
                paint[g.key(x,j)]=kind=="full" and r-l==1 and floor or false
            end
        end
        b.wall,b.wallOwner,b.wallRows,b.wallHeight=true,t,1,height
        -- The recessed north panels expose floor in front of the base.
        paint[g.key(x,t)]=c.mid>=0x284 and c.mid<=0x286 and floor or false
    end
    for z=g.z0,math.min(last,g.z1) do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if not c.void and not c.fringe and c.pair==Plant.pair then
                local id,k,kind=c.mid,g.key(x,z),lid(c.mid)
                if id>=0x29b and id<=0x29e or id==0x2b2 or id==0x2b3 then
                    -- Post feet and baked corner shadows belong to the
                    -- old projection. The field casts the new shadows.
                    paint[k]=floor
                elseif z==last and id>=0x2a9 and id<=0x2ae then
                    -- The cutaway sill ends on either side of the exit mat.
                    local l,r=x+c.extent.l/16,x+c.extent.r/16
                    m:box({l,0,z},{r,.18,z+.5},0x7b7b8b,nil,{[5]=true})
                    m:quad({l,.18,z},{r,.18,z},{r,.18,z+.5},{l,.18,z+.5},l,z,r-l,.5,1.06,nil,Mesh.wallArt)
                    paint[k],c.swept=false,true
                elseif kind and z+2<last then
                    fold(x,z,c,kind)
                end
            end
        end
    end
    draw(m,g,panels,plan,last,u,v)
end
return Plant
