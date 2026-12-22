-- Keels, bulwarks and deckhouses use the live sprite's anchor, material
-- and script offset. Dimensions and UVs are given in source pixels.
local _,module=...
local G=module("geometry")
local V={}
local hull,light,trim,shade=0x848cad,0xf5f7ff,0xd6d6ef,0x52526b
local function deck(p,loop,y,Y,body,cap,rake)
    local x,z=0,0
    for _,q in ipairs(loop) do x,z=x+q[1],z+q[2] end
    x,z=x/#loop,z/#loop
    local mid=p:pt(x,Y,z)
    local l,h
    for i=0,#loop do
        local v=loop[1+(i%#loop)]
        local a,b=v[1],v[2]
        local t=p:pt(a,Y,b)
        local d=p:pt(a+(x-a)*(rake or 0),y,b+(z-b)*(rake or 0))
        if i>0 then
            p.m:solid(t,h,l,d,body,1.08)
            p.m:triangle(mid,h,t,cap)
        end
        l,h=d,t
    end
end

function V.liner(p)
    local form={{1,18},{7,11},{19,5},{34,2},{117,2},{125,5},{127,11},
        {127,25},{125,31},{117,34},{34,34},{19,31},{7,25}}
    deck(p,form,-1.7,7.44,hull,light,.12)
    deck(p,form,7.44,8.52,light,light)
    p:front(34,117,.37,7.47,34.04,34,47,83,7,1.17)
    local planks={{5,18},{16,9},{35,4},{116,4},{124,9},{124,27},{116,32},{35,32},{16,27}}
    deck(p,planks,8.51,8.87,0x947346,0xc0a465)
    p:top(17,120,8.9,27.1,8.92,16,27,8.7,9,1.13)
    p:box(25.71,8.91,12.77,35,10.22,23.23,light)
    p:top(26,35,13.13,22.94,10.29,26,25,9,7)
    local a={{32,18},{34,10},{39,6},{117,6},{120,9},{120,27},{117,30},{39,30},{34,26}}
    deck(p,a,8.85,15.07,hull,trim)
    p:front(39,117,9.12,15.06,30.05,39,39.86,78,4.14,1.26)
    local b={{31,18},{34,9},{39,5},{117,5},{121,9},{121,27},{117,31},{39,31},{34,27}}
    deck(p,b,14.95,15.95,shade,light)
    local c={{37,18},{39,12},{47,8},{111,8},{115,12},{115,24},{111,28},{47,28},{39,24}}
    deck(p,c,15.87,22.44,hull,trim)
    p:front(47,111,15.98,22.29,28.04,47,29.3,64,5.25,1.24)
    deck(p,c,22.4,23.38,light,light)
    p:top(46,111,8.24,27.76,23.47,46.14,15.22,64.64,13.68,1.11)
    p:case(49,23.48,12.12,61.87,26.5,23.88,2,trim,light)
    p:top(50.76,60.09,12.57,23.39,26.58,50,17,10,7.44,1.16)
    p:box(57.34,26.51,17.42,58.4,30.01,18.55,shade)
    for _,x in ipairs({74,90}) do
        p:case(x-1,23.37,10.5,x+13,26.3,25.5,1.65,hull,trim)
        p:case(x,26.17,12,x+11.91,34.52,24,1.31,0xb15225,0xe68c37)
        p:front(x+1.24,x+10.54,26.24,34.28,24.07,x+1.31,16,9.24,4,1.15)
        p:case(x+.29,34.52,12.32,x+11.62,35.67,23.68,1.4,0xffc448,0x303047)
        p:top(x+1.26,x+10.68,13.18,22.82,35.74,x+1.27,10.22,9.5,6.11)
    end
end
-- Join matching horizontal outlines, starting at the forward face.
-- Every glazed facet replaces its wall so the sill and roof meet it
-- exactly even when the windscreen is inclined.
local function shell(levels)
    local shape=G.new()
    for i,loop in ipairs(levels) do
        local below=levels[i-1]
        if below then
            for j,a in ipairs(loop) do
                local k=j%#loop+1
                local group=loop.finish[j] or loop.finish.body
                -- Project the side rows along the ship's axis so the
                -- window posts stay vertical as the bow slopes away.
                local function point(v,u,t)
                    if group=="ports" or group=="windows" then
                        local l=math.min(a[1],loop[k][1],below[j][1],below[k][1])
                        local r=math.max(a[1],loop[k][1],below[j][1],below[k][1])
                        u=(v[1]-l)/(r-l)
                    end
                    return shape:vertex(v,u,t)
                end
                shape:quad(point(below[j],0,1),point(below[k],1,1),
                    point(loop[k],1,0),point(a,0,0),group)
            end
        end
        if not below or i==#levels then
            for j=2,#loop-1 do
                local a,b=j,j+1
                if not below then a,b=b,a end
                shape:tri(shape:vertex(loop[1]),shape:vertex(loop[a]),shape:vertex(loop[b]),below and "roof" or "base")
            end
        end
    end
    return shape
end

-- The two stems sweep back eight pixels between the white deck lip
-- and the waterline. Keep a real opening between the projecting bows.
local sternX=63.6
local runner=G.cached(function()
    local function course(x,y,w,finish)
        local aft=sternX-.06*y
        return {{x,y,-1.7},{x,y,1.7},{x+2,y,w},{54,y,w},{aft,y,w-.55},{aft,y,.55-w},{54,y,-w},{x+2,y,-w},finish=finish}
    end
    return shell({
        course(8.5,-.95,3.3),
        course(6.5,2.4,4,{body="stripe"}),
        course(1,9.3,4,{body="body",[3]="ports",[7]="ports"}),
        course(.25,10.17,4,{body="rim"})
    })
end)
local runnerPaint={body=hull,roof=light,base=shade,rim=trim,stripe=0xad426b,ports=G.art(10,51,44,6,22,1.15)}

-- Both ends lean in towards the roof. Keep the side posts upright.
local function cabin(x,X,y,Y,w,corner,rake,stern)
    return G.cached(function()
        local function course(t,finish)
            local u,h=x+rake*t,y+(Y-y)*t
            local a=w-corner
            local aft=X-stern*t
            local shoulder=w-2.2
            return {{u,h,-a},{u,h,a},{u+corner,h,w},{aft-3,h,w},{aft,h,shoulder},{aft,h,-shoulder},
                {aft-3,h,-w},{u+corner,h,-w},finish=finish}
        end
        return shell({
            course(0),course(.19,{body="body",[5]="frame"}),
            course(.84,{"glass","wing","windows","post","rear","post","windows","wing"}),
            course(1,{body="rim",[5]="post"})
        })
    end)
end
-- The two dark panes step down from the grille to the stern rail.
-- Their pale surrounds meet along the shared cabin edge at x=55.5.
local lower=cabin(13,61,8.85,15.56,10,4,4.6,5.5)
local upper=cabin(26.5,55.5,15.56,20.44,8.21,2.66,3.5,3.5)
local glazing={body=0x9ca5bd,rim=trim,roof=light,rear=0x3a3a6b,post=0x8c8c9c,frame=0xdee6ef,
    glass=G.art(39,45,10,2,22,1.12),
    wing=G.art(39,45,5,2,22,1.12),windows=G.art(33,45,17,2,22,1.12)}

-- The transom continues the nearly vertical ends of the runners.
local bridge=G.cached(function()
    local function course(y,x,material)
        return {{9.3,y,6},{9.3,y,28},{x-2,y,28},{x,y,24},{x,y,10},{x-2,y,6},
            finish={body="body",[3]=material,[4]=material,[5]=material}}
    end
    return shell({course(.2,sternX),course(2.4,sternX-.15,"stripe"),course(8.89,sternX-.55,"body")})
end)

-- The thin outer blade ends in an upright dark edge. The diagonal
-- behind it belongs to a wider shoulder set inboard on the runner.
local fin=G.cached(function()
    local function course(x,X,y,w,material)
        return {{x,y,-w},{x,y,w},{X,y,w},{X,y,-w},
            finish={material,material,"edge",material}}
    end
    return shell({
        course(48.5,58,9.95,1.65),
        course(50,57.9,11.4,1.55,"rim"),
        course(51.5,57.6,15.3,1,"body"),
        course(52,57.4,16.2,.9,"lip")
    })
end)
local shoulder=G.cached(function()
    local function course(x,y,w)
        return {{56,y,-w},{56,y,w},{x,y,w},{x,y,-w},finish={body="body",[3]="slope"}}
    end
    return shell({course(63,10,1.85),course(57.8,14.55,1.45)})
end)
local finPaint={body=0xa4acc5,edge=shade,slope=trim,rim=hull,lip=light,roof=light}

function V.ferry(p)
    for _,z in ipairs({6,28}) do p:shape(runner(),runnerPaint,{0,0,z}) end
    p:shape(bridge(),{body=hull,roof=trim,stripe=0xad426b})
    -- The dark rail sits behind the lower pane between the two hulls.
    p:case(61,8.85,9,63,10.15,25,.75,shade,hull)
    for _,z in ipairs({10,16.5,23}) do p:box(61.5,10.15,z,63,10.7,z+1,trim) end
    p:shape(lower(),glazing,{0,0,17})
    -- The sprite folds the windscreens into both roofs. Only project
    -- the painted stripes and grille onto the solid white deck caps.
    p:top(21.6,27.7,10.8,14.4,15.64,19,34,7,2)
    p:top(21.6,27.7,19.6,23.2,15.64,19,40,7,2)
    p:shape(upper(),glazing,{0,0,17})
    p:top(37.14,49.3,11.4,22.6,20.52,36,30,14,12)
    for _,side in ipairs({-1,1}) do
        p:shape(shoulder(),finPaint,{0,0,17+side*10.4})
        p:shape(fin(),finPaint,{0,0,17+side*12.4})
    end
end
return V
