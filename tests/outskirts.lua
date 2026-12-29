-- Slopes eased onto the paths beside them, and the rock and woods beyond
-- the edge of every map. Run from the repository root with
-- luajit tests/outskirts.lua.
local function noop() end
local import=assert(loadfile("tools/papermon_modules.lua"))({art={ground=noop,rim=noop,tile=noop,twin=noop},water={wet=noop}})
local Tiers,Outskirts,Banks=import("tiers"),import("outskirts"),import("banks")
local rise=.375
local function near(a,b) return math.abs(a-b)<1e-6 end

-- Which border fills the cells between two maps.
do
    local function map(x,z,w,h,first) return {x=x,z=z,w=w,h=h,layout={borderMids={first}}} end
    local wood,hill=map(0,0,20,20,0x14),map(20,4,30,10,0x71)
    local city,sea=map(20,-30,30,30,0x14),map(0,40,60,20,0x1d9)
    local function sources(...) return Outskirts.owner({...}) end
    for _,owner in ipairs({sources(wood,hill),sources(hill,wood)}) do
        -- The wood and the hillside part along the line between the maps,
        -- not along the diagonal where one becomes the nearer.
        for z=-12,35 do
            local inside=z>=0 and z<20
            for x=8,19 do
                if not inside then assert(owner(x,z)==wood,"rock took the ground above a wood") end
            end
            for x=20,40 do
                if z<4 or z>=14 then assert(owner(x,z)==hill,"trees spilled across the hillside at "..x..","..z) end
            end
        end
        -- Past both of them the nearer one carries on.
        assert(owner(-3,-3)==wood and owner(53,-3)==hill)
    end
    -- Rock runs on past the end of a wood that also reaches the cell.
    local beside=map(50,-30,30,30,0x14)
    assert(sources(hill,beside)(45,-6)==hill and sources(beside,hill)(45,-6)==hill,"wood cut into the hillside")
    -- Two hillsides both count, and which one is named never depends on
    -- the order the player met them in.
    local ridge=map(50,-30,30,33,0x71)
    local a,b=sources(hill,ridge)(45,-6)
    local c,d=sources(ridge,hill)(45,-6)
    assert(a==c and b==d and a~=b and a and b,"border depends on the order of the maps")
    -- Land comes before open water where both reach the cell. Along one
    -- column the nearer map fills it.
    local shore=map(20,20,20,10,0x14)
    assert(sources(sea,shore)(5,25)==shore,"sea climbed onto the land")
    assert(sources(sea,wood)(5,30)==sea and sources(sea,wood)(5,29)==wood,"shore moved off the halfway line")
    assert(sources(city)(-200,-200)==city,"cell without a border")
end

-- The planner shares its table of profiles with the void.
local shapes
do
    local plan=Outskirts.plan
    function Outskirts.plan(_,_,_,list) shapes=list end
    Banks.plan({x0=0,z0=0,x1=-1,z1=-1,bankHeight=rise,cells={},at=noop},noop)
    Outskirts.plan=plan
    assert(shapes and shapes[0x71],"void planned without the profiles")
end

-- Rock that runs out against a path far below it comes down to the path,
-- and climbs away from there one course a cell.
do
    local function eased(rows)
        local g={bankHeight=rise,cells={},x0=0,z0=0,x1=#rows[1]-1,z1=#rows-1}
        function g:at(x,z) return self.cells[z*1024+x] end
        local rock={}
        for z,row in ipairs(rows) do for x,c in ipairs(row) do
            if c.stamp then
                c.bankEdges=assert(shapes[c.stamp])
                c.bankBase=c.base*rise
                rock[#rock+1]={c,x-1,z-1}
            end
            g.cells[(z-1)*1024+x-1]=c
        end end
        Tiers.ease(g,rock,rise,function() return rise end,noop)
        return g
    end
    local function stone(stamp,base) return {stamp=stamp,base=base,coll=7} end
    local function path(level,coll) return {climb=true,coll=coll or 0,plate=level*rise} end
    local function stands(g,x,z,want)
        for i,h in ipairs(Tiers.heights(g:at(x,z),rise)) do
            assert(near(h,want[i]*rise),("corner %d of %d,%d stands at %g, not %g"):format(i,x,z,h/rise,want[i]))
        end
    end
    -- Ordinary floors and the ones that can meet wild Pokemon.
    for _,coll in ipairs({0,0x2b}) do
        local g=eased({{stone(0x71,3)},{stone(0x71,3)},{path(0,coll)}})
        stands(g,0,1,{1,1,0,0})
        assert(near(Tiers.heights(g:at(0,0),rise)[3],rise),"rock tore behind the eased edge")
    end
    -- A course beside its own path is right as it is.
    local g=eased({{stone(0x71,1)},{stone(0x7c,0)},{path(0)}})
    assert(not (g:at(0,0).warp or g:at(0,1).warp),"level tier moved")
    -- A rear rim hides what stands behind it, up to its own crest. Rock
    -- brought down behind one meets that crest, and the rim becomes a cap.
    g=eased({{stone(0x71,4),path(2)},{stone(0x6c,0),path(2)}})
    stands(g,0,0,{2,2,2,1})
    stands(g,0,1,{1,2,1,1})
    assert(g:at(0,1).capCorners,"rim left standing in level rock")
    -- The finished mesh follows, between the corners as well as on them.
    local m={vertices={{0,1,0},{5,1,5},{6,1,6},{5.5,1,5.5},{4.9,1,6.1}}}
    Tiers.bend(m,2,5,5,{0,0,-.5,.25},{1,1,.5,1.25},{})
    for i,h in ipairs({1,1,.5,1-.0625,1.25}) do assert(near(m.vertices[i][2],h),"mesh left its eased corners") end
    -- A foot that is flat already stays there.
    m={vertices={{5,1,5},{5.875,0,5.5},{6,0,6}}}
    Tiers.bend(m,1,5,5,{0,-.5,0,0},{1,0,0,1},{})
    for i,h in ipairs({1,0,0}) do assert(near(m.vertices[i][2],h),"slope sank below its lowest corner") end
    -- A round flank runs out into the straight edge of a level cap.
    m={vertices={{5.25,1,5},{5.25,1,5.5},{5.25,1,6}}}
    Tiers.bend(m,1,5,5,{0,0,0,0},{1,0,0,1},{false,false,true,false})
    for i,h in ipairs({1,1-.0625,.75}) do assert(near(m.vertices[i][2],h),"flank ends above the cap beside it") end
    -- Two cells share every edge, and both have to put it at one height,
    -- whatever the rest of the cell does. One of a pair can be the lower,
    -- or have a cap round the corner that the other one lacks.
    local function edge(x,q,level,straight)
        local e={vertices={{6,1,5},{6,1,5.125},{6,.25,5.75},{6,0,5.9375},{6,0,6}}}
        Tiers.bend(e,1,x,5,q,level,straight)
        return e.vertices
    end
    local a=edge(5,{0,0,1,0},{1,1,1,0},{true})
    local b=edge(6,{0,0,0,1},{1,2,1,1},{})
    for i,p in ipairs(a) do assert(near(p[2],b[i][2]),"two cells split the edge that they share") end
    assert(near(a[4][2],1) and a[2][2]>1,"shared edge lost its foot or its relief")
end

-- A map as rows of finished ground. A digit is a path at that level, and
-- a letter is level rock whose top stands there: a is 1, b is 2. An
-- equals sign is a painted apron, which lies flat. A dot is no part of it.
local function world(rows,x0,z0,x1,z1,options)
    options=options or {}
    local h,w=#rows,#rows[1]
    local g={x0=x0,z0=z0,x1=x1,z1=z1,bankHeight=rise,layout="here",grounds=options.grounds,
        cave=options.cave,sight=options.sight,cells={}}
    function g:at(x,z) return self.cells[z*1024+x] end
    local voids={}
    for z=z0,z1 do for x=x0,x1 do
        local c={mid=0x71}
        g.cells[z*1024+x]=c
        if x>=0 and x<w and z>=0 and z<h and rows[z+1]:sub(x+1,x+1)~="." then
            local s=rows[z+1]:sub(x+1,x+1)
            local level=tonumber(s)
            local rock=options.rock and options.rock(x,z)
            c.layout="here"
            if rock then
                c.bankEdges,c.bankBase,c.warp=assert(shapes[rock[1]]),rock[2]*rise,{}
                c.mid=rock[4] or c.mid
                for i=1,4 do c.warp[i]=rock[3][i]*rise end
            elseif level then c.plate=level*rise
            elseif s=="=" then c.layered,c.rockScale,c.cliff=true,0,true
            else
                local top=(s:byte()-96)*rise
                -- A patch cannot settle rock whose neighbours it does not see.
                local rim=math.min(x-x0,x1-x,z-z0,z1-z)
                if rim<(options.unsettled or 0) then top=top+rise end
                c.bankEdges,c.bankBase=shapes[0x71],top-rise
                c.capCorners={top,top,top,top}
                local below=rows[z+2]
                if options.drop and below and below:sub(x+1,x+1)=="=" then c.bankEnd=0 end
            end
        else
            c.void,c.outer=true,true
            c.edgeX,c.edgeZ=math.max(0,math.min(w-1,x)),math.max(0,math.min(h-1,z))
            if options.cross then options.cross(c,x,z) end
            if options.lake and options.lake(x,z) then
                c.outer,c.beh=nil,0x15
            else voids[#voids+1]={c,x,z} end
        end
    end end
    Outskirts.plan(g,voids,rise,shapes,function(behavior) return behavior==0x15 end)
    return g,voids
end
local function corners(g,x,z)
    local c=g:at(x,z)
    return Tiers.heights(c,c.bankRise or rise)
end
-- The void has no cracks of its own, and no step that a slope of one
-- course a cell cannot take.
local function sound(g,voids,what)
    local seen={}
    for _,q in ipairs(voids) do
        local c,x,z=unpack(q)
        assert(c.bankEdges and c.joinStamp,what..": unshaped rock")
        local h=corners(g,x,z)
        for i,p in ipairs({{x,z},{x+1,z},{x+1,z+1},{x,z+1}}) do
            local k=p[2]*1024+p[1]
            assert(not seen[k] or near(seen[k],h[i]),what..": crack at "..p[1]..","..p[2])
            seen[k]=h[i]
        end
        for i=1,4 do
            assert(math.abs(h[i]-h[i%4+1])<rise*1.01,what..": sheer step at "..x..","..z)
        end
    end
    return seen
end

-- Every contour that reaches the edge of the map runs straight on.
do
    local rows={"cccccc","cccccc","bbbbbb","bbbbbb","aaaaaa","aaaaaa","000000","000000","000000"}
    local g,voids=world(rows,-8,-8,13,16)
    sound(g,voids,"terraces")
    for _,x in ipairs({-1,-4,-8,6,9,13}) do
        for z=0,4 do
            local want,h=corners(g,x<0 and -1 or 6,z),corners(g,x,z)
            for i=1,4 do assert(near(h[i],want[i]),"contour bent away from the edge at "..x..","..z) end
        end
    end
    -- It meets the rock on the edge at the height that rock stands at.
    assert(near(corners(g,-1,0)[2],3*rise) and near(corners(g,-1,3)[2],2*rise),"void missed the edge of a tier")
    assert(near(corners(g,2,-1)[4],3*rise),"void missed the crest of the map")
end

-- Rock closes in behind open ground that runs off the map. The bottom of
-- a flight between two low toes stays open.
do
    local g,voids=world({"000000","000000","000000"},-6,-6,11,8)
    sound(g,voids,"clearing")
    assert(near(corners(g,2,-1)[4],0) and near(corners(g,2,-2)[1],rise),"no bank behind a clearing")
    g,voids=world({"000000000","000000000","aaa000aaa"},-6,-6,14,10)
    sound(g,voids,"opening")
    assert(near(corners(g,1,3)[1],rise) and near(corners(g,4,3)[1],0),"void missed the foot of the map")
end

-- Between two hillsides the ground does not sink into a hollow. A lawn
-- on the nearer edge gives way to rock on the other one.
do
    local rows={"cc0000","cc0000","cc0000","cccccc","cccccc","cccccc"}
    local function cross(c,x,z)
        if x>5 and z<0 then c.crossX,c.crossZ=0,0 end
    end
    local alone=world(rows,-6,-6,14,10)
    local g=world(rows,-6,-6,14,10,{cross=cross})
    assert(near(corners(alone,9,-3)[1],rise),"nothing to fill in between the hillsides")
    assert(near(corners(g,9,-3)[1],3*rise),"hollow between two hillsides")
end

-- Two parts of an edge can be far apart in height. The rock beyond them
-- closes the difference one course a cell.
do
    local g,voids=world({"000000eeeeee","000000eeeeee","000000eeeeee"},-12,-14,23,14)
    local low,high=math.huge,0
    for _,q in ipairs(voids) do
        local _,x,z=unpack(q)
        if z<=-3 or z>=5 then
            local h=corners(g,x,z)
            for i=1,4 do
                assert(math.abs(h[i]-h[i%4+1])<rise*1.01,"sheer step beyond an uneven edge at "..x..","..z)
                low,high=math.min(low,h[i]),math.max(high,h[i])
            end
        end
    end
    assert(high-low>=3*rise,"uneven edge flattened")
end

-- A flat apron runs on flat in front of the map. The tiers beside it stay
-- up along the side of the map and come down past their own end, a course
-- a row. A flank that drops onto the apron ends a row sooner.
for _,drop in ipairs({false,true}) do
    local rows={"ccc=ccc","ccc=ccc","ccc=ccc","ccc====","ccc===="}
    local g,voids=world(rows,-9,-1,16,16,{cave=true,drop=drop})
    local tiers={}
    for _,q in ipairs(voids) do
        local _,x,z=unpack(q)
        if x==3 or x>3 and x<7 and z>4 then
            for _,h in ipairs(corners(g,x,z)) do assert(near(h,0),"apron stopped at the edge of the map") end
        else tiers[#tiers+1]=q end
    end
    for k,h in pairs(sound(g,tiers,"apron")) do
        local x=(k+512)%1024-512
        local z=(k-x)/1024
        local last=x<4 and 5 or drop and 2 or 3
        assert(near(h,math.max(0,3-math.max(0,z-last,-z))*rise),"tier missed the apron at "..x..","..z)
    end
end
-- A corner that is lower than the rest does not dent the tiers around it.
do
    local g,voids=world({"gf==","gf==","gf==","gf=="},-9,-1,12,12,{cave=true})
    local tiers={}
    for _,q in ipairs(voids) do if q[2]<2 then tiers[#tiers+1]=q end end
    local seen=sound(g,tiers,"creased end")
    for x=-9,0 do for z=4,12 do
        assert(near(seen[z*1024+x],math.max(0,11-z)*rise),"dent in the tiers at "..x..","..z)
    end end
end

-- Easing can press a rim flat just where it turns off the map. The turn
-- still runs straight on from there, by whichever side it leaves. The
-- ground behind it climbs back without a rim that nobody painted.
do
    local rows={"aaaaaa","aaaaaa","aaaaaa","aaaaaa","aaaaaa","aaaaaa"}
    local all={-1,-1,-1,-1}
    -- The turn and its warp, the rim after it, and the flank beyond.
    local sides={
        north={0x7b,{0,-1,-1,-1},0x7c,0x73},south={0x6b,{-1,-1,-1,0},0x6c,0x73},
        west={0x6d,{0,-1,-1,-1},0x75,0x6c},east={0x6b,{-1,0,-1,-1},0x73,0x6c}
    }
    for side,q in pairs(sides) do
        -- How far along that side a cell or a corner lies, and how far out.
        local function place(along,out,cell)
            local last=cell and 5 or 6
            if side=="north" then return along,-out elseif side=="south" then return along,last+out
            elseif side=="west" then return -out,along else return last+out,along end
        end
        local function build(rock)
            local g,voids=world(rows,-8,-8,13,13,{cave=true,rock=function(x,z)
                for along=0,5 do
                    local a,b=place(along,0,true)
                    if a==x and b==z then return rock(along) end
                end
            end})
            return g,sound(g,voids,"pressed turn on the "..side)
        end
        local g,seen=build(function(along)
            return along==2 and {q[1],1,q[2]} or along>2 and {q[3],1,all}
        end)
        local function height(along,out)
            local x,z=place(along,out)
            return seen[z*1024+x]/rise
        end
        for out=1,6 do for along=-2,12 do
            assert(near(height(along,out),along<3 and 1 or 2),"pressed turn stopped at the "..side.." edge")
        end end
        for along=0,6 do assert(near(height(along,0),1),"void left the "..side.." edge of the map") end
        for out=1,3 do
            assert(g:at(place(2,out,true)).bankEdges==shapes[q[4]],"no flank beyond the "..side.." edge")
            for _,along in ipairs({0,3,5,8}) do
                assert(g:at(place(along,out,true)).capCorners,"rim of its own beyond the "..side.." edge")
            end
        end
        -- Rock pressed down all along an edge hides no turn. Neither does a
        -- rim that easing moved by more than its own course.
        for _,rock in ipairs({
            function() return {q[3],1,all} end,
            function(along) return along>2 and {q[3],2,{-2,-2,-2,-2}} end
        }) do
            _,seen=build(rock)
            for along=0,6 do assert(near(height(along,1),1),"void rose behind the "..side.." edge") end
        end
    end
end

do
    local rows={"aaaaaa","aaaaaa","aaaaaa","aaaaaa","aaaaaa","aaaaaa"}
    local function rock(x,z)
        if z==0 then return x==2 and {0x7b,1,{0,-1,-1,-1}} or x>2 and {0x7c,1,{-1,-1,-1,-1}} end
    end
    -- Both corners look back to the same turn. Only the nearer corner
    -- has enough range left to see it, unless the whole cave was surveyed.
    for _,cave in ipairs({true,false}) do
        local g=world(rows,-8,-8,13,13,{cave=cave,rock=rock})
        local h=corners(g,9,-3)
        assert(near(h[1],2*rise) and near(h[2],(cave and 2 or 1)*rise),"shared turn ignored the corner's sight limit")
    end
end

-- A cave draws level rock out in the void as one bare tile. A cap that
-- climbs is not level, whatever lies around it.
do
    local g={cave=true,bankHeight=rise,cells={},sample=function() return 0,0 end,sampleOr=function() return 0,0 end}
    function g:at() return {outer=true,void=true} end
    local function drawn(q)
        local tops={}
        local m={vertices={},indices={}}
        function m:floor(_,_,_,_,y) tops={y,y,y,y} end
        function m:quad(a,b,c,d) tops={a[2],b[2],c[2],d[2]} end
        Banks.draw(m,g,0,0,{outer=true,void=true,bankEdges=shapes[0x71],bankBase=0,capCorners=q,joinStamp=0x351,fillStamp=0x351})
        return tops
    end
    for _,q in ipairs({{1,1,1,1},{2,2,1,1},{1,2,2,1},{1,1,1,2}}) do
        for i,h in ipairs(drawn(q)) do assert(near(h,q[i]),"sloped rock drawn level") end
    end
end

-- The patch follows the player, onto the maps next door as well. The part
-- of the void that two patches both show stands at one height in each, on
-- the ground of the layout where the edge is too far off to count. A cave
-- is sampled whole, so there no edge is.
do
    local rows={}
    for z=1,40 do rows[z]=(z%16<4 and "c" or z%16<8 and "b" or z%16<10 and "a" or "0"):rep(40) end
    for _,ground in ipairs({0,2*rise}) do
        local heights={}
        for _,x in ipairs({-30,-16,-9,0,9,18,30,39}) do for _,z in ipairs({-30,-16,-9,0,9,18,30,39}) do
            local g=world(rows,x-32,z-30,x+32,z+30,{grounds={here=ground},unsettled=3})
            for v=z-10,z+10 do for u=x-13,x+13 do
                if g:at(u,v).void then
                    local h=corners(g,u,v)
                    for i=1,4 do
                        local k=(v*1024+u)*4+i
                        assert(not heights[k] or near(heights[k],h[i]),"void moved with the player at "..u..","..v)
                        heights[k]=h[i]
                    end
                end
            end end
        end end
        assert(near(heights[(3*1024-28)*4+1],ground+rise),"distant rock left the ground of its layout")
        assert(near(heights[(2*1024-13)*4+1],3*rise),"contour stopped in view of the map")
    end
    local g=world(rows,-40,-40,79,79,{cave=true})
    assert(near(corners(g,-40,2)[1],3*rise),"contour of a cave stopped short")
end

-- A cell that two patches both draw finds the same rock along the edge in
-- each, also out past a corner of the map. Here a turn that easing pressed
-- flat, and the end of a low bank beside open ground, lie at every distance
-- from there.
do
    local all={-1,-1,-1,-1}
    local size,radius,margin=22,9,8
    local function flip(rows)
        local out={}
        for x=1,#rows[1] do
            local row={}
            for z=1,#rows do row[z]=rows[z]:sub(x,x) end
            out[x]=table.concat(row)
        end
        return out
    end
    for _,run in ipairs({1,3,4,7,8,9,13}) do for _,turned in ipairs({false,true}) do for _,open in ipairs({false,true}) do
        local rows={}
        for z=1,size do rows[z]=open and ("a"):rep(size-1-run)..("1"):rep(run+1) or ("a"):rep(size) end
        if turned then rows=flip(rows) end
        local function rock(x,z)
            if turned then x,z=z,x end
            if z~=0 or open then return end
            if x==size-1-run then return {turned and 0x6d or 0x7b,1,{0,-1,-1,-1}} end
            if x>=size-run then return {turned and 0x75 or 0x7c,1,all} end
        end
        local heights={}
        for at=7,size+16,3 do
            local x,z=at,-8
            if turned then x,z=z,x end
            local reach=radius+margin
            local g=world(rows,x-reach,z-reach,x+reach,z+reach,{rock=rock})
            for v=z-radius,z+radius do for u=x-radius,x+radius do
                -- Closer than the edge of the map itself has to be in view.
                if g:at(u,v).void and math.max(-u,-v,u+1-size,v+1-size)<=margin then
                    for i,h in ipairs(corners(g,u,v)) do
                        local k=((v+99)*1024+u+99)*4+i
                        assert(not heights[k] or near(heights[k],h),("run of %d moved at %d,%d"):format(run,u,v))
                        heights[k]=h
                    end
                end
            end end
        end
    end end end
end

-- The rock follows its edge as far out as the view can show, and the patch
-- holds that edge wherever the player stands before it is replaced. A phone
-- cannot survey any more, so there the edge counts for as far as it is held.
do
    local function patch(width,height,phone)
        local rx,rz=math.ceil(width*.73)+13,math.max(22,math.ceil(height*1.22)+11)
        local travel=7.4
        if phone then rx,rz,travel=rx+7,math.min(rz+7,math.ceil(height*.9+6+15.4)),14.4 end
        local sight,margin=Outskirts.view(width,height,rx,rz,travel,8,phone)
        assert(phone and margin==8 or not phone and margin>=8,"wrong survey at "..height)
        for _,q in ipairs({{width*.6+1,rx,sight.x},{height*.8+1.3,rz,sight.z}}) do
            local seen,radius,reach=unpack(q)
            assert(reach>=14,"view gave up an edge close by")
            assert(reach==14 or seen+travel+reach<=radius+margin,"edge out of the patch at "..height)
            assert(phone or reach>=seen,"edge given up in view at "..height)
        end
        return sight,margin
    end
    for _,q in ipairs({{14,9},{15,10},{17.75,10}}) do
        local sight,margin=patch(q[1],q[2])
        assert(sight.x==14 and sight.z==14 and margin==8,"ordinary view changed its reach")
    end
    for height=9,90 do for _,aspect in ipairs({1,1.5,16/9,21/9}) do patch(height*aspect,height) end end
    for height=20,40 do patch(17,height,true) end
    local rows={"cccccccc","cccccccc","cccccccc"}
    local function reaches(out,sight)
        local g=world(rows,-40,-40,47,42,{sight=sight})
        return near(corners(g,4,-out)[1],3*rise)
    end
    -- The last courses on the way out slope down to the ground of the layout.
    assert(reaches(12) and not reaches(16),"rock left the edge of the map too soon")
    assert(reaches(28,{x=14,z=30}) and not reaches(32,{x=14,z=30}),"wider view kept the ordinary reach")
end

-- A flat apron next to a pressed turn keeps the void at its own fall. No
-- course is won back there, so the rims on it stay as they are.
do
    local g=world({"aaa=aaa","aaa=aaa","aaa=aaa"},-8,-8,13,13,{cave=true,rock=function(x,z)
        if z==0 and x>3 then return x==4 and {0x7b,1,{0,-1,-1,-1}} or {0x7c,1,{-1,-1,-1,-1}} end
    end})
    for x=0,6 do
        local c=g:at(x,-1)
        assert(x==3 or not c.capCorners and c.bankEdges[1]=="back","rim beside the apron lost at "..x)
    end
end

-- Where the void continues one map, it can run beside the rock of another.
-- The ground at the foot of that rock stays level for a cell. Past its end
-- the void meets the open ground as anywhere else.
do
    local g,voids=world({"bbbbbbbb","bbbbbbbb","bbbb....","aaaa....","aaaa....","0000...."},-6,-6,14,12,
        {cross=function(c,x) if x>3 then c.edgeX,c.edgeZ=math.min(x,7),1 end end,
        rock=function(_,z) if z==4 then return {0x7c,0,{0,0,0,0}} end end})
    sound(g,voids,"foreign foot")
    for z=3,4 do
        for x,level in pairs({[4]=1,[5]=1,[6]=2,[7]=2}) do
            assert(near(corners(g,x,z)[1],level*rise),"slot at the foot of a slope at "..x..","..z)
        end
    end
    assert(near(corners(g,5,2)[1],2*rise),"void left the edge that it continues")
    assert(near(corners(g,4,5)[1],0) and near(corners(g,5,5)[1],rise),"foot ran on past the end of the rock")
end

-- Water that borders the map ends every contour. The rock on its far side
-- rises one course from the shore, whatever the edge across the water does.
do
    for _,turned in ipairs({false,true}) do
        local rows=turned and {"bbaaa00","bbaaa00","bbaaa00","bbaaa00"} or {"bbbb","bbbb","aaaa","aaaa","aaaa","0000","0000"}
        local function at(x,z) if turned then return z,x end return x,z end
        -- The foot of a cliff on the near shore is no foot on the far one.
        local g,voids=world(rows,-6,-6,13,13,{grounds={here=0},
            lake=function(x,z) x,z=at(x,z) return x>3 and x<8 and z>=2 end,
            rock=function(x,z) x,z=at(x,z) if z==4 then return {turned and 0x75 or 0x7c,0,{0,0,0,0}} end end})
        for z=3,12 do
            local h=corners(g,at(8,z))
            assert(near(h[1],0) and near(h[turned and 4 or 2],rise),"bank off the shore at "..z)
            for x=9,12 do
                for _,y in ipairs(corners(g,at(x,z))) do assert(near(y,rise),"contour crossed the water at "..x..","..z) end
            end
        end
        for x=4,12 do assert(near(corners(g,at(x,0))[1],2*rise),"contour stopped short of the lake at "..x) end
        sound(g,voids,"lake")
    end
end

-- A cave paints the foot of a slope to match what lies below it. The slope
-- keeps that foot off the map. Level rock out there stays plain, and so does
-- a slope that easing moved.
do
    local function stamp(cave,painted,warp)
        local g=world({"bbb","bbb","aaa","aaa"},-4,-4,6,7,{cave=cave,rock=function(x,z)
            if z==2 then return {0x7c,1,warp or {0,0,0,0},painted} end
            if z==3 then return {0x71,0,{0,0,0,0},0x2cf} end
        end})
        for x=4,6 do assert(g:at(x,2).joinStamp==g:at(3,2).joinStamp,"foot changed out in the void") end
        assert(g:at(3,3).joinStamp==(cave and 0x291 or 0x71),"painted detail repeated on level rock")
        return g:at(3,2).joinStamp
    end
    assert(stamp(true,0x2e1)==0x2e1 and stamp(true)==0x71,"slope lost its painted foot")
    assert(stamp(false,0x70)==0x7c,"outdoor slope copied its neighbour")
end

-- With no map in reach the rock lies level.
do
    local cells={}
    local g={x0=0,z0=0,x1=4,z1=4,bankHeight=rise,cells=cells}
    function g:at(x,z) return self.cells[z*1024+x] end
    local voids={}
    for z=0,4 do for x=0,4 do
        local c={mid=0x71,void=true,outer=true}
        cells[z*1024+x],voids[#voids+1]=c,{c,x,z}
    end end
    Outskirts.plan(g,voids,rise,shapes)
    for _,h in pairs(sound(g,voids,"empty")) do assert(near(h,rise),"rock without a map is not level") end
end

-- Outskirts.view caches identical parameters and invalidates on any argument change,
-- and Outskirts.plan reuses internal buffers without leaking across grid sizes.
do
    local s1,m1=Outskirts.view(18,12,27,26,7.4,8,false)
    local s2,m2=Outskirts.view(18,12,27,26,7.4,8,false)
    assert(s1==s2 and m1==m2,"Outskirts.view missed cache hit")
    local s3,m3=Outskirts.view(40,26,43,43,7.4,8,false)
    assert(s3~=s1 and (s3.x~=s1.x or s3.z~=s1.z or m3~=m1),"Outskirts.view returned stale sight")
    local s4,m4=Outskirts.view(40,26,43,43,7.4,8,true)
    assert(s4~=s3 and m4==8,"Outskirts.view ignored fixed flag")
    -- Large cliffed world followed by a tiny flat world must not retain old levels.
    local bigRows={}
    for z=1,12 do bigRows[z]="dddddddddddd" end
    world(bigRows,-12,-12,23,23)
    local small,smallVoids=world({"000","000"},-3,-3,5,4)
    sound(small,smallVoids,"shrunk buffer")
    assert(near(corners(small,1,-1)[4],0) and near(corners(small,1,-2)[1],rise),
        "Outskirts.plan retained stale heights from a larger grid")
end
print("Verified borders between maps, continued contours and patch stability")
