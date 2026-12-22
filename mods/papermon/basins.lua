-- Pool tiles contain water, false shadows, ladder fragments, portholes
-- and the underside of the walkway. Rebuild the surfaces independently.
local _,module=...
local Art,P,C=module("art"),module("parts"),module("contour")
local Shell,Water,Exhibits=module("shell"),module("water"),module("exhibits")
local Mesh=module("mesh")
local B={}
-- The front edge has three rows of trim above five rows of exposed
-- piling. Convert the painted rise once for the mesh and standing poses.
local pixel=1/(16*Mesh.indoorRise)
local underside,deck=5*pixel,8*pixel
local pileOffset={[0x2bd]=4,[0x2bb]=12,[0x2c7]=12}
local blue,night,metal,white=0x5883a5,0x535874,0x96a9b5,0xe6edf2
local function path(g,x,z)
    local c=g:at(x,z)
    return c and (c.poolDeck or c.poolTile)
end
local profile={
    occupied=path,foot=.024,lip=.014,inset=.059,radius=.18,bevel=pixel,
    bottom=underside,underside=0x7d798b,split=1/3,shade=1.09,
    height=function() return deck end,
    materials=function(g,_,x,z)
        local u,v=g:sampleOr(0x2c1,x,z)
        local r,t=g:sampleOr(0x2b2,x,z)
        return u,v,1,1,r,t+13/16,1,3/16
    end
}

local function ladder(p,dir)
    -- Uprights return into the tile surround. The rungs continue
    -- through the plane of the water instead of stopping above it.
    for _,x in ipairs({2.27,13.73}) do
        local foot=dir==1 and -3.49 or 19.49
        local water=8-dir*2
        p:lathe(x,foot,1.71,1.65,.018,.69,night,metal)
        p:lathe(x,foot,1,1,.69,7.36,metal,white)
        p:lathe(x,water,1,1,-1.23-deck*16,9.3+deck*16,metal,white)
        local a,b=math.min(foot,water),math.max(foot,water)
        p:case(x-1,6.81,a-.92,x+1,8.35,b+.92,.53,metal,white)
        p:box(x-.59,.32,water+.86,x+.59,7.84,water+1.013,white)
        p:foot(x,foot,4.2,4.55,.59)
    end
    for y=2.77,-1.23-deck*16,-3.5 do
        p:box(2.69,y,7.29-dir*2,13.31,y+.53,8.71-dir*2,night)
        p:box(2.69,y+.53,7.29-dir*2,13.31,y+1.24,8.71-dir*2,white)
    end
end
local function stage(p)
    p:case(.31,0,-.51,15.69,6.76,16.22,.71,night,metal)
    p:front(.69,15.31,.16,6.54,16.27,.42,16.25,15.16,7.58,1.19)
    p:case(.01,6.57,-1,15.99,7.41,16.59,.66,blue,metal)
    p:top(.54,15.46,-.41,16.06,7.46,.74,.05,14.52,15.45)
    p:foot(8,9,13,16,.47)
end
function B.lane(m,g,x,z,c)
    Water.tile(m,g,x,z,c,0x291)
    g:stand(x,z,deck)
    C.cell(m,g,x,z,profile,c)
    -- Each shadow stamp below a span records whether a post is present
    -- and which half it occupies. Leave the water open between supports.
    local nextCell=g:at(x,z+1)
    if nextCell and not nextCell.poolDeck then
        local offset=pileOffset[nextCell.mid]
        if offset then
            local p=P.at(m,g,x,z)
            local h=underside*16
            p:lathe(offset,13,2,2.1,-1,h-.5,0x948b83,night)
            p:lathe(offset,13,2.85,2.35,h-2,2,0x62627b,night)
            p:lathe(offset,13,2.4,2.8,-.4,1.8,0xaccdd5,0xcddee6)
            p:foot(offset,13,10,8,.58)
        end
    end
    if c.mid==0x2a4 and g:mid(x,z+1)==0x2ac then
        stage(P.at(m,g,x,z,nil,nil,deck))
        g:stand(x,z,deck+7.46/16)
    elseif c.mid==0x2d2 then
        Exhibits.statue(P.at(m,g,x,z,x,z-1,deck))
    end
end
local function classify(g,l,r,top,bottom)
    local ts=g.sources[g.primary]
    local blank=Art.tile(ts,0x2c1)
    if not blank then return false end
    local ivory=Art.pixel(ts,blank,8,7)
    if ivory<0 then return false end
    local tiles=0
    for z=top,bottom-1 do for x=l,r-1 do
        local c=g:at(x,z)
        if not c or c.void or not c.extent or c.extent.n==0 then return false end
        local t=Art.tile(ts,c.mid)
        if not t then return false end
        if t.deck==nil then
            local n=0
            for j=1,15,2 do for i=1,15,2 do
                if Art.pixel(ts,t,i,j)==ivory then n=n+1 end
            end end
            t.deck=n>=25
        end
        -- Accept the covered platform and the complete two-cell statues
        -- even when no part of the walkway is visible through them.
        local id=c.mid
        if t.deck or id==0x2a4 or id==0x2d2 or id==0x2d0 or id==0x2d1 then
            c.poolDeck=true
            tiles=tiles+1
        elseif c.coll~=0x29 or c.beh~=0x15 then
            -- Dry tiles share the walking plane and close the deck contour.
            c.poolTile=true
        end
    end end
    return tiles>0
end
local function edge(m,g,x,z)
    local function wet(i,j)
        local c=g:at(i,j)
        return c and not c.poolDeck and c.coll==0x29 and c.beh==0x15
    end
    local function cap(l,t,r,b)
        m:box({l,-.06,t},{r,deck+.085,b},blue)
        m:box({l,deck+.085,t},{r,deck+.131,b},white)
    end
    if wet(x,z+1) then cap(x,z+.923,x+1,z+1.043) end
    if wet(x,z-1) then cap(x,z-.043,x+1,z+.077) end
    if wet(x-1,z) then cap(x-.043,z,x+.077,z+1) end
    if wet(x+1,z) then cap(x+.923,z,x+1.043,z+1) end
end
-- The complete back wall contains windows flagged as water. Splitting
-- its height at each collision flag would cut holes through the cornice.
local function surround(m,g,l,r,top,bottom)
    -- The outer stamps have eight painted columns on each side.
    local left,right=l-.5,r+.5
    local fold=7/16
    local back=top-fold/Mesh.indoorDepth
    local height=deck+(top-fold)/Mesh.indoorRise
    local width=right-left
    m:box({left,-.4,back},{right,height,top},night,nil,{[5]=true,[6]=true})
    m:quad({left,height,back},{right,height,back},{right,height,top},{left,height,top},left,0,width,fold,1.06)
    local start,stop=l+.5,r-.5
    m:quad({start,height,top},{stop,height,top},{stop,deck,top},{start,deck,top},start,fold,stop-start,top-fold,1.115)
    -- Turn the cornice down both sides. Repeat the plain bay beside
    -- the corner so the stripes keep their pitch without duplicating windows.
    local function side(inner,outer,post)
        local x=math.min(inner,outer)
        local west=outer<inner
        local a,b=top,bottom
        if not west then a,b=b,a end
        m:solid({outer,height,a},{outer,height,b},{outer,-.4,b},{outer,-.4,a},night,nil,true)
        -- The post projects half a tile. Its extra eight rows belong on
        -- the lid, and its foot occupies the first half of the floor stamp.
        local front=top+.5
        local postEdge=west and start or stop
        local cap=math.min(outer,postEdge)
        m:quad({cap,height,top},{cap+1,height,top},{cap+1,height,front},{cap,height,front},cap,fold,1,.5,1.06)
        m:quad({x,height,front},{x+.5,height,front},{x+.5,height,bottom},{x,height,bottom},x,front,.5,bottom-front,1.06)
        local function endFace(u,z)
            m:quad({u,height,z},{u+.5,height,z},{u+.5,deck,z},{u,deck,z},post,fold+.5,.5,top-fold,1.115)
        end
        local function panel(at,t,f,u,v)
            local span=f-t
            if west then t,f=f,t end
            m:quad({at,height,t},{at,height,f},{at,deck,f},{at,deck,t},u,v,span,top-fold,1.09)
        end
        endFace(post,front)
        panel(postEdge,top,front,post,fold+.5)
        for z=top,bottom-1 do
            panel(inner,math.max(z,front),z+1,l+1,fold)
        end
        endFace(x,bottom)
    end
    side(l,left,l)
    side(r,right,r-.5)
    for x=l,r-1 do
        g:contact(x+.5,top,1.21,.84,.42,deck)
        if g:mid(x,top-2)==0x2cb then
            local p=P.at(m,g,x,top,x,top-2)
            p:light(8,6,25,45,.114,.181,.22)
        end
    end
end
function B.draw(m,g)
    if g.primary~="building__rom_082d4d1c" or not g.whole then return false end
    local w,h=g.layout.trueWidth or g.layout.width,g.layout.trueHeight or g.layout.height
    local l,r,top,bottom=1,w-1,nil,h-1
    for z=0,h-2 do
        local n=0
        for x=l,r-1 do
            local c=g:at(x,z)
            if c and c.coll==0 then n=n+1 end
        end
        if n>=(r-l)*.65 then top=z; break end
    end
    if not top or top<2 or not classify(g,l,r,top,bottom) then return false end
    local u,v=g:sampleOr(0x281,l,top)
    surround(m,g,l,r,top,bottom)
    for z=top,bottom-1 do
        for x=l,r-1 do
            local c=g:at(x,z)
            if c.poolDeck then B.lane(m,g,x,z,c)
            elseif c.coll==0x29 and c.beh==0x15 then
                Water.tile(m,g,x,z,c,0x291)
                if c.mid==0x2a8 then ladder(P.at(m,g,x,z,nil,nil,deck),1)
                elseif c.mid==0x2c6 then ladder(P.at(m,g,x,z,nil,nil,deck),-1) end
            else
                g:stand(x,z,deck)
                m:floor(x,z,1,1,deck,u,v,1)
                edge(m,g,x,z)
                if c.doorRug then Shell.exit(m,g,x,z,deck) end
            end
        end
    end
    return true
end
return B
