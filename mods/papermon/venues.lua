-- Recognize structural wall runs before converting their contents. An
-- assembly owns its painted tiles, shadow tiles and the floor underneath.
local _,module=...
local Shell,Market,Clinic=module("shell"),module("market"),module("clinic")
local V={}
local venueKind=module("venuekind")
local function survey(g)
    local kind=venueKind[g.primary]
    if not kind then return end
    local market=kind=="market"
    local W,H=g.layout.trueWidth or g.layout.width,g.layout.trueHeight or g.layout.height
    local function mid(x,z)
        if x<0 or x>=W or z<0 or z>=H then return -1 end
        return g:mid(x,z)
    end
    local sections={}
    local last=-1
    local function room(x,z)
        local c=g:at(x,z)
        return mid(x,z)>=0 and c and not c.void and c.extent and c.extent.n>0 and not c.fringe
    end
    for z=0,H-1 do
        for x=0,W-1 do
            local id=mid(x,z)
            if id== (market and 0x290 or 0x2a0) or not market and id==0x33f then
                local r=x+1
                while r<W and room(r,z) and mid(r,z)~=(market and 0x291 or 0x2a6) do r=r+1 end
                if r>=W or mid(r,z)~=(market and 0x291 or 0x2a6) then return end
                local bottom=z+2
                while room(x,bottom) do bottom=bottom+1 end
                sections[#sections+1]={left=x,right=r+1,top=z,openLeft=id==0x33f,
                    bottom=bottom}
                last=math.max(last,bottom-1)
            end
        end
    end
    if #sections==0 then return end
    -- Recover the inside mitre of a stepped footprint from consecutive
    -- north-facing wall runs. Both runs share the same end vertex.
    for i=2,#sections do
        local a,b=sections[i-1],sections[i]
        if b.openLeft then
            b.joinX=a.right
            a.joinZ=b.top+1-(b.left-a.right)
        end
    end
    local u,v=g:sample(0x281)
    if not u then return end
    local plan={cells={},sections=sections,style=market and "blue" or "amber",
        floor={u,v},x0=0,z0=0,x1=W-1,z1=H-1}
    for _,s in ipairs(sections) do
        for z=s.top+2,s.bottom-1 do
            local a=s.left
            if s.openLeft then
                local near=plan.cells[g.key(a-1,z)]
                while a>0 and room(a-1,z) and not near do
                    a=a-1
                    near=plan.cells[g.key(a-1,z)]
                end
            end
            for x=a,s.right-1 do
                local id=mid(x,z)
                local left=not room(x-1,z)
                local right=not room(x+1,z)
                local front=(z==last)
                local corner=front and ((left and -1) or (right and 1)) or nil
                local decal=not market and ((id>=0x289 and id<=0x28b) or
                    (id>=0x291 and id<=0x293) or (id>=0x299 and id<=0x29b)
                    or (id>=0x368 and id<=0x36d) or (id>=0x370 and id<=0x375)
                    or (id>=0x378 and id<=0x37d))
                plan.cells[g.key(x,z)]={corner=corner,original=decal,
                    door=g:at(x,z).doorRug}
            end
        end
    end
    plan.populate=market and Market.populate or Clinic.populate
    return plan
end

function V.draw(m,g)
    local plan=survey(g)
    if not plan then return false end
    -- Cut the well only for a complete descending flight. The two
    -- half-tiles outside the rails keep their original floor UVs.
    for _,obj in ipairs(g.catalogue or {}) do
        if obj.key=="club_terminal" then
            -- The pedestal and its painted shadow share the first half
            -- of a floor tile with the cable emblem below.
            local x,z=obj.x+obj.w-1,obj.z+1
            local k=g.key(x,z)
            if plan.cells[k] and plan.cells[k].original then
                plan.cells[k]=nil
                m:floor(x,z,1,.5,0,plan.floor[1],plan.floor[2])
                m:floor(x,z+.5,1,.5,0,x,z+.5)
            end
        elseif obj.key=="escalator_down" then
            local u,v=unpack(plan.floor)
            local z,zEnd=obj.top,obj.top+obj.h
            local back,front=obj.art[2]/16,(obj.art[2]+obj.art[4])/16
            for x=obj.left,obj.left+obj.w-1 do
                for j=z,zEnd-1 do plan.cells[g.key(x,j)]=nil end
                m:floor(x,z,1,back,0,u,v)
                m:floor(x,z+front,1,obj.h-front,0,u,v+front%1)
            end
        end
    end
    Shell.venue(m,g,plan)
    for z=plan.z0,plan.z1 do
        for x=plan.x0,plan.x1 do plan.populate(m,g,x,z,g:mid(x,z)) end
    end
    return true
end
return V
