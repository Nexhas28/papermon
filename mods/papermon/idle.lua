-- A stationary field still animates NPCs, foliage and water. Throttle only
-- that background work; player and camera changes need the very next frame.
local Idle={}
-- Another character in the middle of a step needs every frame too, or a
-- scripted walk past a waiting player is only drawn at the idle rate.
local Objects
local walked=-1
function Idle.walking(now)
    Objects=Objects or require("src.core.game3.objects")
    for _,id in ipairs(Objects._order or {}) do
        local o=Objects._byId[id]
        if o and o.moving and o.visible and not o.hidden and not o.invisible then
            walked=now
            return true
        end
    end
    -- Cover the single still tick between two steps, and the resting pose.
    return now>=walked and now-walked<.1
end
function Idle.frame(last,now,ctx,player,canReuse,def)
    if ctx.transition or player.moving or player.jumping then return end
    local same=last and last.x==ctx.cam.x and last.y==ctx.cam.y
        and last.px==player.px and last.py==player.py and last.facing==player.facing
        and last.visible==player.visible and last.surfing==player.surfing and last.biking==player.biking
        and last.width==ctx.width and last.height==ctx.height and last.vw==ctx.vw and last.vh==ctx.vh
        and last.level==ctx.level
    if canReuse and same and now-last.time<1/15 then
        if canReuse(def) then return last end
        -- A patch swap needs a new image and pose record, even
        -- between mobile refreshes. Keep the next animation tick on time.
        now,same=last.time,false
    end
    return {time=now,x=ctx.cam.x,y=ctx.cam.y,px=player.px,py=player.py,facing=player.facing,
        visible=player.visible,surfing=player.surfing,biking=player.biking,
        width=ctx.width,height=ctx.height,vw=ctx.vw,vh=ctx.vh,level=ctx.level},same and last
end

-- Only known, time-independent room materials in light.glsl qualify.
-- Leave flowing water, wind, outdoor light and new materials on the live path.
local fixed={[-4]=true,[-3]=true,[-2]=true,[-1]=true,[0]=true,[5]=true,[6]=true,
    [16]=true,[21]=true,[22]=true,[27]=true,[29]=true}
function Idle.fixed(vertices)
    for _,v in ipairs(vertices) do if not fixed[v[9]] then return false end end
    return true
end
function Idle.room(g,m)
    if g.outdoor or g.cave or g.water or g.overlook or g.instances or not g.whole then return false end
    return Idle.fixed(m.vertices)
end

-- Compare the actual packed poses, including texture coordinates, hidden
-- sprites and contact silhouettes. Stationary events share immutable rows.
local function equal(a,b)
    if #a~=#b then return false end
    for i=1,#a do if a[i]~=b[i] then return false end end
    return true
end
local function sameMesh(a,b)
    if a.texture~=b.texture or #a.vertices~=#b.vertices or not equal(a.indices,b.indices) then return false end
    for i,v in ipairs(a.vertices) do
        local k=v[9]
        if k~=4 and k~=26 and k~=7 and k~=30 then return false end
        local other=b.vertices[i]
        if v~=other and not equal(v,other) then return false end
    end
    return true
end
-- Item balls, boulders and signs are submitted as whole models. Compare the
-- uploaded mesh, placement and atlas slot of each one in drawing order.
local function sameProps(a,b)
    a,b=a and a.draws or {},b and b.draws or {}
    if #a~=#b then return false end
    for i,p in ipairs(a) do
        local q=b[i]
        if p.live or p[1]~=q[1] or p[2]~=q[2] or p.hideReflection~=q.hideReflection then return false end
        for j=1,p[2] do
            local x,y=p[3][j],q[3][j]
            if x~=y and not (equal(x[1],y[1]) and equal(x[2],y[2]) and equal(x[3],y[3])) then return false end
        end
    end
    return true
end
function Idle.poses(frame,last)
    return last and frame.body and last.body and not frame.painted
        and (frame.outline==last.outline or frame.outline and last.outline and equal(frame.outline,last.outline))
        and sameMesh(frame.body,last.body) and sameMesh(frame.marks,last.marks)
        and sameProps(frame.body.props,last.body.props)
end
function Idle.unchanged(frame,last,sun,radius)
    frame.sun,frame.radius=sun,radius
    frame.paintVersion=sun.grid.paintVersion
    return frame.matched and last.sun==sun and (sun.filtered or sun.props) and last.paintVersion==frame.paintVersion
        and last.radius==radius
end
return Idle
