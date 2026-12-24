-- Stair runs can cross a map seam. Count actual risers once per row
-- across all lanes, from the bottom up. A landing contributes no rise.
-- Every surface above the stairs receives the same accumulated offset.
local _,module=...
local P,Masonry=module("parts"),module("masonry")
local T={}
local pair="general__rom_082d4b84"
-- Nineteen risers climb the four courses of rock beside them.
local risers,courses=19,4
-- Each bit marks one of four quarter-tile treads from north to south.
-- Other quarters carry a landing, wall shadow or an overprinted arch.
local tread={
    [0x2dd]=0,[0x2de]=0,[0x2df]=0,
    [0x2cb]=3,[0x2cc]=3,[0x2cd]=1,[0x2ce]=1,[0x2cf]=1,
    [0x2d3]=14,[0x2d4]=14,[0x2d5]=14,[0x2d6]=14,[0x2d7]=14,
    [0x2db]=3,[0x2dc]=3
}
local rails={
    [0x2c8]=1,[0x2c9]=1,[0x2ca]=1,[0x2d1]=2,[0x2d2]=2,
    [0x2d8]=1,[0x2d9]=1,[0x2da]=1,[0x2e1]=1,[0x2e2]=1
}
local function isStep(bits,index) return math.floor(bits/2^index)%2==1 end
function T.plan(g)
    if not g.sources[pair] then return end
    local low,high,rows=nil,nil,{}
    local run={}
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if c.pair==pair and not c.void and tread[c.mid] and c.coll==0 then
                rows[z]=tread[c.mid]
                low=low or z
                high=z
                run[#run+1]={x,z,c}
                c.flight=true
            end
        end
    end
    if not low then return end
    local heights,count={},0
    local start,finish=low*4,(high+1)*4
    for j=finish-1,start,-1 do
        if isStep(rows[math.floor(j/4)] or 0,j%4) then count=count+1 end
        heights[j]=count
    end
    if count==0 then
        for _,q in ipairs(run) do q[3].flight=nil end
        return
    end
    -- A map drawn on its own holds only part of the flight. Its landing
    -- still meets a whole course of rock.
    local level=math.max(1,math.floor(count*courses/risers+.5))*g.bankHeight
    for j,n in pairs(heights) do heights[j]=n*level/math.max(1,count) end
    heights[finish]=0
    g.grade=function(z)
        local k=z*4
        if k<=start then return level end
        if k>=finish then return 0 end
        local j=math.floor(k)
        return heights[j]+(heights[j+1]-heights[j])*(k-j)
    end
    g.terrace={run=run,low=low,high=high}
end
function T.tile(m,g,x,z,c)
    if not g.grade or c.pair~=pair then return false end
    if c.flight then
        for i=1,3 do
            m:joint(x,z+i*.25)
            m:joint(x+1,z+i*.25)
        end
        local mid=c.mid
        if mid==0x2d6 and g:mid(x-1,z)==0x2d5 and g:mid(x+1,z)==0x2d7 then
            local arch=g:mid(x,z-1)
            if arch==0x2de or arch==0x2ce then
                Masonry.arch(m,g,x-1,z-.54,x,z-.5,0,true)
            end
        end
        return true
    end
    local t=rails[c.mid]
    if not t then return false end
    local p=P.at(m,g,x,z)
    local metal,ivory=0x63846b,0xd6e6c5
    -- One long rail sits next to several horizontal treads. Its
    -- foundation must extend below the lowest of them, including
    -- rows where only some quarters contribute rise.
    local drop=g.grade(z)-g.grade(z+1)
    p:box(0,-.16-16*drop,0,16,6.32,16,metal)
    p:box(.64,6.28,0,15.36,8.48,16,ivory)
    local u,v=g:sampleOr(0x2c8,x,z,c.pair)
    local q=P.at(m,g,x,z,u,v)
    q:top(.66,15.34,0,16,8.54,.71,0,14.58,16,1.08)
    if t==2 then
        p:case(.58,8.53,-1.13,15.42,11.44,17.13,1.5,0x52526b,ivory)
        p:case(2.07,11.32,.29,13.93,33.71,15.71,1.34,metal,ivory)
        for i=0,4 do
            p:box(3.54,12.75+i*3.92,15.61,12.46,14.58+i*3.92,15.94,0x94ad9c)
        end
        p:case(.33,32.08,-.12,15.67,37.67,16.12,1,metal,ivory)
        p:case(1.09,37.59,.77,14.91,39.58,15.23,1.33,0x94ad9c,ivory)
    end
    return true
end
-- Only the stairs and their rails slope. Rock climbs beside them in tiers
-- and the ground at either end is level, so both keep whole courses.
local function flat(c) return not (c.void or c.flight or rails[c.mid]) end
local function shelf(g,z) return math.floor(g.grade(z+1)/g.bankHeight+.5)*g.bankHeight end
function T.shelve(g,rock)
    if not g.grade then return end
    local s=g.survey or g
    for z=s.z0,s.z1 do
        local level=shelf(g,z)
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if level>0 and flat(c) and not rock(g,x,z) then c.plate=level end
        end
    end
end
-- T.finish adds the slope to the whole patch. Take it out of a level cell
-- in advance and leave the cell at its own height.
function T.level(m,g,c,z,draw)
    local rise=g.grade
    if not (rise and flat(c)) then return draw() end
    local first,lift=#m.vertices+1,c.bankEdges and 0 or shelf(g,z)
    -- Props add the grade or the lift of their own accord.
    g.grade,g.lift=nil,lift
    draw()
    g.grade,g.lift=rise,nil
    for i=first,#m.vertices do
        local v=m.vertices[i]
        local s=v[3]
        v[2]=v[2]+lift-rise(s)
        if s>g.terrace.low and s<g.terrace.high+1 then v[8]=v[8]+v[7]*(rise(s+.05)-rise(s-.05))*10 end
    end
end
-- Transform the terrain, but emit treads after the change of height
-- so their top faces and their front risers remain horizontal and plumb.
function T.finish(m,g)
    if not g.grade then return end
    local rise=g.grade
    for i,v in ipairs(m.vertices) do
        if g.checkpoint and i%1750==0 then g.checkpoint(g) end
        local z=v[3]
        v[2]=v[2]+rise(z)
        if z>g.terrace.low and z<g.terrace.high+1 then
            local a,b,c=v[6],v[7],v[8]-v[7]*(rise(z+.05)-rise(z-.05))*10
            local len=math.sqrt(a*a+b*b+c*c)
            v[6],v[7],v[8]=a/len,b/len,c/len
        end
    end
    for _,q in ipairs(g.terrace.run) do
        local x,z,c=unpack(q)
        local u,v=g:sampleOr(0x2d4,x,z,pair)
        local l,t=g:sampleOr(0x2cc,x,z,pair)
        for i=0,3 do
            local a=z+i*.25
            local b=a+.25
            local H=rise(a)
            if isStep(tread[c.mid],i) then
                local h=rise(b)
                m:quad({x,H,a},{x+1,H,a},{x+1,H,b},{x,H,b},u,v+.25,1,.125,1.09)
                m:quad({x,H,b},{x+1,H,b},{x+1,h,b},{x,h,b},u,v+.375,1,.125,1.08)
                -- Where a tread ends at sloping ground, the riser,
                -- horizontal surface and graded border enclose a triangle.
                -- Its three vertices are shared with those exact surfaces.
                for side=-1,1,2 do
                    local other=g:at(x+side,z)
                    if not (other and other.flight) then
                        local edge=x+(side+1)*.5
                        if side<0 then
                            m:tri({edge,H,a},{edge,H,b},{edge,h,b},
                                u,v+.375,u+1,v+.375,u+1,v+.5,1.01)
                        else
                            m:tri({edge,H,b},{edge,H,a},{edge,h,b},
                                u+1,v+.375,u,v+.375,u+1,v+.5,1.01)
                        end
                    end
                end
            elseif (c.mid==0x2db or c.mid==0x2dc) and i>=2 then
                m:floor(x,a,1,.25,H,x,a)
            else m:floor(x,a,1,.25,H,l,t+.5+(i%2)*.25) end
        end
    end
    g.terrace=nil
end
return T
