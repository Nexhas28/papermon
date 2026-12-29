-- Live Game3 poses. Keep the engine's frame selection, palette, offsets and
-- scripted visibility. Only the positions of the textured quads change.
local mod,module = ...
local Mesh = module("mesh")
local Camera = module("camera")
local Idle = module("idle")
local Water = module("water")
local Props = module("props")
local Targets = module("targets")
local Player = require("src.core.game3.player")
local Objects = require("src.core.game3.objects")
local Sprites = require("src.core.game3.ow_sprites")
local Effects = require("src.core.game3.field_effects")
local Surf = require("src.core.game3.surf_bob")
local Voyage = require("src.core.game3.ss_anne_cutscene")
local FieldView = require("src.core.game3.field_view")
local Follower = require("src.world.game3.Follower")
local World = require("src.core.game3.map")
local Neighbors = require("src.core.game3.ghosts")
local Script = require("src.core.game3.scripting.space")
local lg = love.graphics
local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs
local A = {}
local atlas, oldActors, oldGround
local poses,full,spareActors,spareGround
local sx,sy = 1/16,1/16
local cursor,row,height
local effects = {}
local scratch = {a1={},a2={},a3={},a4={},pose={},labels={}}
local cache,painting,posesReady
local function paint()
    if painting then return end
    lg.push("all")
    painting=true
    lg.setCanvas(atlas)
    lg.origin()
    lg.setShader()
    lg.setDepthMode()
    lg.setColorMask(true,true,true,true)
    lg.setMeshCullMode("none")
    lg.setScissor()
    if atlas==poses and cache.ready then Targets.erase(0,272,512,272)
    else lg.clear(0,0,0,0) end
    if atlas==poses then posesReady=true end
    lg.setColor(1,1,1,1)
    lg.setBlendMode("alpha")
    if atlas==poses then cache.ready=true end
end

-- LinkTags expects an actor's native 16px cell. Keep the two foot vertices
-- of each live pose until the complete actor mesh has been rebased.
local function anchor(m,index,obj,gid)
    local sheet=gid and Sprites.getDraw(gid)
    m.tags=m.tags or {}
    m.tags[#m.tags+1]={kind=obj and "npc" or "player",eventObject=obj,graphicsId=gid,
        left=m.vertices[index],right=m.vertices[index-1],offset=sheet and sheet.drawOffY or 0}
end
local drawTags
function A.labels(ctx,tags,cam,centre)
    if not tags then return end
    if drawTags==nil then
        -- Earlier Game3 hosts do not provide the link nameplate renderer.
        local ok,api=pcall(require,"src.ui.game3.link_tags")
        drawTags=ok and api.draw or false
    end
    if not drawTags then return end
    local visible=scratch.labels
    for i=#visible,1,-1 do visible[i]=nil end
    local sx0,sy0=ctx.vw/ctx.width,ctx.vh/ctx.height
    for i=1,#tags do
        local a=tags[i]
        local l,r=a.left,a.right
        local px,py,_,unit=Camera.project(cam,(l[1]+r[1])*.5-centre[1],l[2],l[3]-centre[2])
        local x,y=ctx.vw*.5+px*sx0,ctx.vh*cam.originY+py*sy0
        if x>=0 and x<ctx.vw and y>=0 and y<ctx.vh+2*unit*sy0 then
            a.x,a.y,a.unit=x-8,y-16,unit/16
            visible[#visible+1]=a
        end
    end
    -- The host draws the badge, proximity plate or activity icon and pops
    -- the billboard transform. Preserve its own sprite and name metrics.
    local function billboardAt(x,y)
        for i=1,#visible do
            local a=visible[i]
            if a.x==x and a.y==y then
                lg.push()
                lg.translate(x+8,y+16)
                lg.scale(a.unit*sx0,a.unit*sy0)
                lg.translate(-x-8,-y-16-a.offset)
                return true
            end
        end
    end
    if #visible>0 then drawTags(visible,nil,0,0,ctx.vw,ctx.vh,billboardAt) end
    for i=#visible,1,-1 do visible[i]=nil end
end

-- Pack visible poses below the floor effects.
local function slot(w,h)
    paint()
    if cursor+w>511 then cursor,row,height=1,row+height+2,0 end
    if row+h>atlas:getHeight()-1 then return end
    local x=cursor
    cursor,height=cursor+w+2,max(height,h)
    return x,row
end

-- Mesh:quad copies all coordinates before returning. Share the four
-- temporary corners between upright sprites and stamps on the floor.
local function rectangle(m,l,r,top,base,far,near,u,v,w,h,kind)
    local a1,a2,a3,a4=scratch.a1,scratch.a2,scratch.a3,scratch.a4
    a1[1],a1[2],a1[3]=l,top,far
    a2[1],a2[2],a2[3]=r,top,far
    a3[1],a3[2],a3[3]=r,base,near
    a4[1],a4[2],a4[3]=l,base,near
    m:quad(a1,a2,a3,a4,u,v,w,h,1,nil,kind or 8)
end
local function billboard(m,x,y,z,u,v,w,h,kind)
    local l,r=x-w*sx/2,x+w*sx/2
    local top=y+h*sy
    rectangle(m,l,r,top,y,z,z,u,v,w,h,kind or 4)
end

-- Kind 26 keeps the live pose and sun shadow, excluding only the
-- reflected camera when a field script requests it.
local function actorKind(hidden) return hidden and 26 or 4 end

local function stamp(m,x,z,width,support,lift)
    m:contactShadow(m.grid,x,z,width,support or 0,lift)
end

local function sheetCanvas(h)
    local image=lg.newCanvas(512,h,{dpiscale=1})
    image:setFilter("nearest","nearest")
    return image
end
local function prepare(front,reset,grid)
    if front then full=full or sheetCanvas(512)
    else poses=poses or sheetCanvas(544) end
    atlas=front and full or poses
    -- Repack on a layout edit even when the room keeps its texture.
    -- Different atlas offsets can round a sprite edge to the next texel.
    if reset or not cache or cache.full or cache.grid.texture~=grid.texture or cache.revision~=grid.revision then
        cache={x=1,y=4,h=0,revision=grid.revision}
    end
    if cache.grid~=grid then
        cache.grid=grid
        cache.events=setmetatable({},{__mode="k"})
    end
    if front then paint() end
    cursor,row,height=1,front and 244 or 276,0
end

-- Keep ordinary poses above a separate transient strip for custom draws,
-- fades and effects. Reclaim a full atlas only between frames.
local function cached(sheet,frame,mirror)
    local q=sheet.quads[frame]
    if not q then return end
    local bank=cache[q]
    local p=bank and bank[mirror]
    if p and p.image==sheet.image then return p.x,p.y end
    local w,h=sheet.width,sheet.height
    if cache.x+w>511 then cache.x,cache.y,cache.h=1,cache.y+cache.h+2,0 end
    if cache.y+h>271 then cache.full=true;return end
    local x,y=cache.x,cache.y
    paint()
    lg.setColor(1,1,1,1)
    lg.draw(sheet.image,q,mirror and x+w or x,y,0,mirror and -1 or 1,1)
    cache.x,cache.h=x+w+2,math.max(cache.h,h)
    if not bank then bank={};cache[q]=bank end
    bank[mirror]={x=x,y=y,image=sheet.image}
    return x,y
end

-- The host's scenery override omits the native hull passes. Keep its
-- animation sequence, projecting the wake onto the sea and smoke at the
-- stack where it was emitted, even after the vessel has moved on.
local function sailing(m,g,x,z)
    if not Voyage.isActive() then return end
    local wash=Voyage._wake
    if wash and Voyage._wakeImage and Voyage._wakeQuads then
        local u,v=slot(16,32)
        local q=Voyage._wakeQuads[wash.frame or 0]
        if q and u then
            lg.setColor(1,1,1,1)
            lg.draw(Voyage._wakeImage,q,u,v)
            local a=x+3.27+(wash.x2 or 0)*.018
            rectangle(g,a,a+1.54,.012,.012,z-1,z+1,u,v,16,32)
        end
    end
    local smokes=Voyage._smokes
    if not Voyage._smokeImage or not Voyage._smokeQuads or not smokes then return end
    for i=1,#smokes do
        local s=smokes[i]
        local u,v=slot(16,16)
        local q=Voyage._smokeQuads[s.frame or 0]
        if q and u then
            lg.setColor(1,1,1,1)
            lg.draw(Voyage._smokeImage,q,u,v)
            local drift=(Voyage._boatOffset or 0)-(s.boatOffsetAtSpawn or 0)+(s.x2 or 0)
            local X=x+1.957+drift/16
            billboard(m,X,2.14+(s.timer or 0)*.013,z+.12,u,v,16,16,8)
        end
    end
end
-- Put a small ring of ripples on the water at the live effect origin.
local function ripples(m,x,z,level)
    Water.ripple(m,x,(level or 0)+.027,z,.322,.498,.56,12)
end
local function seatAt(grid,x,z)
    if not grid.seats then return 0 end
    local i,j=floor(x+.5),floor(z+.5)
    local c=grid:at(i,j)
    if not c or not c.seat then return 0 end
    local d=max(abs(x-i),abs(z-j))
    local t=max(0,min(1,(.5-d)/.39))
    return t*t*(3-2*t)
end
-- The rendered frame can end above its bounding box. Keep animation
-- offsets intact and move only the shadow to the visible soles.
local gaps=setmetatable({},{__mode="k"})
local function footGap(sheet,frame)
    local data=sheet.imageData
    local q=sheet.quads and sheet.quads[frame]
    if not data or not q then return 0 end
    local bank=gaps[data]
    if not bank then bank={};gaps[data]=bank end
    if bank[q] then return bank[q] end
    local x,y,w,h=q:getViewport()
    for gap=0,h-1 do
        for col=x,x+w-1 do
            local _,_,_,alpha=data:getPixel(col,y+h-1-gap)
            if alpha>=.5 then bank[q]=gap;return gap end
        end
    end
    bank[q]=0
    return 0
end

local function pose(m,g,gid,px,py,dir,phase,flip,opts,dx,dy,mounted,support,seat,noMirror)
    local sheet=Sprites.getDraw(gid)
    if not sheet then return end
    local w,h=sheet.width,sheet.height
    local u,v
    local ox,oy=sheet.drawOffX or 0,sheet.drawOffY or 0
    local reusable=atlas==poses and (not opts or (opts.alpha or 1)==1)
    local frame,mirrored=Sprites.pose(sheet,dir,phase,flip,opts)
    if mirrored then ox=-ox end
    if reusable then u,v=cached(sheet,frame,not not mirrored) end
    if not u then
        u,v=slot(w,h)
        if not u or not Sprites.draw(gid,u+w/2-8-ox,v+h-16-oy,0,0,dir,phase,flip,opts) then return end
    end
    local x,z=px/16+.5,py/16+.78
    local base=(support or 0)+.02-((dy or 0)+oy)*sy
    if sheet.inanimate or gid==108 or gid==151 then
        local boat=gid==108 or gid==151
        local pz=py/16+.55+(boat and (oy-16)/16 or 0)
        local y=(support or 0)+.014-(dy or 0)/16
        local px0=x+((dx or 0)+ox)/16
        local placed,shadow=Props.place(m.props,gid,sheet,px0,y,pz,u,v,opts)
        if placed then
            if shadow then stamp(g,px0,pz,shadow,support) end
            if gid==151 then sailing(m,g,px0,pz) end
            return
        end
    end
    local swimming=opts and opts.swimming and not sheet.inanimate
    if swimming then base=base-.116 end
    if mounted then base=base+.45 end
    -- Keep the sprite's hips over a seat, with its feet in front of
    -- the cushion. Retain the intact frame throughout the approach.
    local seated=not mounted and not swimming and not sheet.inanimate and (seat or 0) or 0
    if seated>0 then
        z=z+.16*seated
        base=base-math.min(support*.66,3.8*sy)*seated
    end
    local centre=x+((dx or 0)+ox)*sx
    local kind=actorKind(noMirror or opts and opts.hideReflection)
    if sheet.inanimate then
        billboard(m,centre,base,z,u,v,w,h,kind)
        return
    end
    if g.grid.narrowDeck then z=z+g.grid:footOffset(px/16,py/16) end
    local gap=footGap(sheet,frame)
    -- Clip the submerged rows before drawing the upright sprite. At
    -- the front of a bath they can otherwise project through the rim.
    if g.grid.springs and not mounted then
        local cell=g.grid:at(math.floor(px/16+.5),math.floor(py/16+.5))
        if cell and cell.beh==0x28 then
            local level=cell.plate or 0
            local cut=math.min(h-1,math.max(0,math.ceil((level-base)/sy)))
            m:actorQuad(centre,base+cut*sy,z-.21,u,v,w,h-cut,sx,sy,actorKind(true),math.max(0,gap-cut),level)
            return
        end
    end
    if swimming then
        -- Only padding above the water separates the visible pose from its reflection.
        gap=math.max(0,gap+math.min(0,base)/sy)
        ripples(g,centre,z-gap*sx/Mesh.indoorDepth)
    end
    m:actorQuad(centre,base,z,u,v,w,h,sx,sy,kind,gap,support)
    -- Outdoors the sun pass already projects this frame onto the terrain.
    if not g.grid.outdoor and base>=-.02 and not swimming and not mounted and (not opts or (opts.alpha or 1)>.25) then
        local foot=z-.42*seated-gap*sx/Mesh.indoorDepth
        local sp=scratch.pose
        sp.u,sp.v,sp.w,sp.h=u,v,w,h-gap
        g:contactShadow(g.grid,centre,foot,1,support or 0,-(dy or 0),sp)
    end
end

-- A renderer may ask for a larger box and a world scale for its pose:
-- renderer:drawSize(facing) -> w,h[,scale]. Scaling the quad keeps every pixel.
local function boxSize(a)
    local r=a.renderer
    if not (r and r.drawSize) then return 48,48,1 end
    local ok,w,h,k=pcall(r.drawSize,r,a.facing)
    if not (ok and tonumber(w) and tonumber(h)) then return 48,48,1 end
    w=min(128,max(48,ceil(w)))
    return w+w%2,min(128,max(48,ceil(h))),min(4,max(.25,tonumber(k) or 1))
end
local function poseBox(w,h)
    local u,v=slot(w,h)
    if not u then return end
    lg.setColor(1,1,1,1)
    lg.setScissor(u,v,w,h)
    return u,v,u+w/2-8,v+h-16
end
local function stand(m,g,px,py,u,v,w,h,k,hidden,dx,dy)
    local grid=g.grid
    local x,z=(px+(dx or 0))/16+.5,py/16+.78
    local support=grid:actorSurface(px/16,py/16)
    local lift=-(dy or 0)
    -- Custom renderers supply a centred pose but no readable source sheet.
    m:actorQuad(x,support+.02+lift*sy,z,u,v,w,h,sx*k,sy*k,actorKind(hidden),0,support)
    if not grid.outdoor then
        local sp=scratch.pose
        sp.u,sp.v,sp.w,sp.h=u,v,w,h
        g:contactShadow(grid,x,z,1,support,lift,sp)
    end
end
local function custom(m,g,a)
    local w,h,k=boxSize(a)
    local u,v,x,y=poseBox(w,h)
    if not u then return end
    local cx,cy=a.x-x,a.y-y
    if a.renderer then a.renderer:draw(a.x,a.y,cx,cy,a.facing,a.walkPhase or 0,false)
    else a:draw(cx,cy) end
    lg.setScissor()
    stand(m,g,a.x,a.y,u,v,w,h,k,a.hideReflection or a.eventObject and a.eventObject.hideReflection)
end

-- A stationary event has the same billboard, contact footprint and prop
-- placement until its sprite or support changes. Keep draw order intact.
local function append(dst,src)
    local dv,sv=dst.vertices,src.vertices
    local di,si=dst.indices,src.indices
    local n,k=#dv,#di
    for i=1,#sv do dv[n+i]=sv[i] end
    for i=1,#si do di[k+i]=n+si[i] end
end
local function event(m,g,obj,gid,px,py,phase,opts,grid,tx,tz)
    if grid.serviceEdges then
        local x=grid:serviceX(px/16,tz)
        if x~=px/16 then
            local sheet=Sprites.getDraw(gid)
            if sheet and not sheet.inanimate then px,tx=x*16,x end
        end
    end
    local key=grid.key(tx,tz)
    local support=grid.propHeights and grid.propHeights[key] or grid:surface(px/16,py/16)
    local ledge=grid.ledgeDepth and grid.ledgeDepth[key]
    if ledge then
        local sheet=Sprites.getDraw(gid)
        if sheet and sheet.inanimate then py=py+ledge*16 end
    end
    pose(m,g,gid,px,py,obj.facing,phase,obj.stepFlip,opts,obj.raiseX,obj.raiseY,false,support,seatAt(grid,px/16,py/16))
end
local function stationary(m,g,obj,gid,px,py,phase,opts,grid,tx,tz)
    local sheet=Sprites.getDraw(gid)
    if not sheet then return end
    local frame,mirror=Sprites.pose(sheet,obj.facing,phase,obj.stepFlip,opts)
    local old=cache.events[obj]
    if not old or old.px~=px or old.py~=py or old.gid~=gid or old.sheet~=sheet or old.frame~=frame
        or old.mirror~=mirror or old.image~=sheet.image or old.hidden~=opts.hideReflection then
        local body,marks=Mesh.new(atlas,0,0,1),Mesh.new(atlas,0,0,1)
        marks.grid=grid
        body.props=Props.batch(atlas,grid.dx,grid.dz,grid)
        event(body,marks,obj,gid,px,py,phase,opts,grid,tx,tz)
        old={px=px,py=py,gid=gid,sheet=sheet,frame=frame,mirror=mirror,image=sheet.image,hidden=opts.hideReflection,
            body=body,marks=marks}
        cache.events[obj]=old
    end
    append(m,old.body)
    append(g,old.marks)
    local props=old.body.props
    -- Prop.upload replaces the shape with its GPU mesh in the live batch.
    -- The placements stay shared, so a later prop must not join this run.
    for _,p in ipairs(props.draws) do
        local calls=m.props.draws
        calls[#calls+1]={p[1],p[2],p[3],hideReflection=p.hideReflection,shared=true}
    end
end
-- The tile a character stands on, and whether the view can reach it.
local function reach(obj,px,py,bounds,compact)
    local tx,tz=floor(px/16+.5),floor(py/16+.5)
    local visible=not bounds or tx>=bounds.minX and tx<=bounds.maxX and tz>=bounds.minZ and tz<=bounds.maxZ
    -- Ships and scripted offsets can reach well beyond the anchor cell.
    if not visible and not compact then
        visible=obj.graphicsId==108 or obj.graphicsId==151 or obj.foreign or (obj.raiseX or 0)~=0 or (obj.raiseY or 0)~=0
    end
    return visible,tx,tz
end

-- Untamed Advanced only appends its actors to Objects.forDraw during
-- FieldView.draw. Our field runs after that call, so read its live pools.
local function untamed()
    local other=mod and mod.find and mod.find("untamed_advanced")
    local engine=other and other.exports and other.exports.engine
    if type(engine)=="table" and type(engine.actors)=="table" then return engine end
end
local function inView(a,bounds,grid)
    if not a.active or not a.visible or a.hidden or a.invisible or not a.draw or not a.px or not a.py then return false end
    local visible,tx,tz=reach(a,a.px,a.py,bounds,grid and grid.compact)
    return visible and (not grid or grid:at(tx,tz))
end
local function encounter(m,g,a,flush)
    -- Allow a 64px pose to jump and an emote to bounce above it.
    local w,h=a.fx and 16 or 64,a.fx and 64 or 88
    local u,v,x,y=poseBox(w,h)
    if not u then return end
    local drawn=a:draw(x,y)
    -- Untamed queues icons for the native front pass. Give each its
    -- own strip so it doesn't appear in the actor's shadow or reflection.
    local iconU,iconV
    if flush then
        if (a.emote or -1)>=0 or (a.icon or -1)>=0 then
            iconU,iconV=slot(16,h)
            if iconU then
                lg.setScissor(iconU,iconV,16,h)
                lg.translate(iconU-x,iconV-v)
            end
        end
        flush()
        if iconU then lg.origin() end
    end
    lg.setScissor()
    if drawn==false then return end
    if not a.fx then stand(m,g,a.px,a.py,u,v,w,h,1,a.hideReflection) end
    if a.fx or iconU then
        local level=g.grid:actorSurface(a.px/16,a.py/16)
        local z=a.py/16+(a.fx and .78 or .83)
        billboard(m,a.px/16+.5,level+.02,z,iconU or u,iconV or v,16,h,8)
    end
end
-- Untamed replaces existing map sprites in Sprites.draw. The native
-- sheet cache would bypass that hook and freeze the idle animation.
local function reskin(m,g,obj,gid,px,py,phase)
    local u,v,x,y=poseBox(64,64)
    if not u then return end
    local drawn=Sprites.draw(gid,x,y,0,0,obj.facing,phase,obj.stepFlip)
    lg.setScissor()
    if drawn then stand(m,g,px,py,u,v,64,64,1,obj.hideReflection,obj.raiseX,obj.raiseY) end
    return drawn
end

local npcOpts={}
local function people(m,g,list,ox,oy,grid,bounds,motion,reskins)
    for i=1,#list do
        local obj=list[i]
        local px=(obj.px or obj.cellX*16)+ox
        local py=(obj.py or obj.cellY*16)+oy
        if motion and obj.moving and not obj.foreign then
            local dx,dy=Camera.substep(obj,motion.phase)
            px,py=px+dx,py+dy
        end
        -- The tilted camera can see past the flat viewport. Pack actors
        -- on the same terrain patch, including rebased neighbour cells.
        local visible,tx,tz=reach(obj,px,py,bounds,grid.compact)
        local cell=visible and grid:at(tx,tz)
        if cell then
            local before=obj.virtualId and #m.indices
            local phase=Objects.walkPhase(obj)
            if obj.foreign and obj.draw then
                custom(m,g,{eventObject=obj,draw=obj.draw,x=px,y=py,facing=obj.facing,
                    walkPhase=phase,stepFlip=obj.stepFlip})
            else
                local gid=obj.graphicsId
                if not gid and obj.def then gid=Script.resolveObjectGraphicsId(obj.def) end
                local replaced=reskins and reskins[tonumber(gid)] and reskin(m,g,obj,gid,px,py,phase)
                if gid and not replaced then
                    local bow=obj.bowFrames or 0
                    npcOpts.frame=obj.customFrame
                    npcOpts.alpha=Objects.fadeAlpha(obj)
                    npcOpts.hideReflection=obj.hideReflection
                    npcOpts.bow=obj.raiseHand or (bow>8 and bow<=40)
                    npcOpts.swimming=cell.water and cell.coll==0x29 and cell.beh==0x15
                    local fixed=atlas==poses and gid~=108 and gid~=151 and not npcOpts.swimming
                        and (npcOpts.alpha or 1)==1 and not obj.moving and not obj.raiseX and not obj.raiseY and not npcOpts.frame
                    local draw=fixed and stationary or event
                    draw(m,g,obj,gid,px,py,phase,npcOpts,grid,tx,tz)
                end
            end
            if before and #m.indices>before then anchor(m,#m.vertices,obj,obj.graphicsId) end
        end
    end
end

local function avatar(ctx,m,g,grid,motion)
    if not Player.isVisible() then return end
    -- This helper resolves the same live pose used by the engine's water
    -- reflections, including fishing, field moves, biking and running.
    local opts,dx,dy=Effects.playerReflectionPose(Player,Sprites)
    local jump=Player.spriteYOffset or 0
    if jump==0 then jump=Player.jumpSpriteY() or 0 end
    local gid=Sprites.playerGraphicsId(ctx.game)
    local px,py=Player.px,Player.py
    if motion then px,py=px+motion.x,py+motion.y end
    pose(m,g,gid,px,py,Player.facing,
        Player.walkPhase(),Player.drawFlip(),opts,dx+(Player.spriteXOffset or 0),dy+jump,
        Player.surfing and not Player.dismounting,grid:actorSurface(px/16,py/16),
        seatAt(grid,px/16,py/16),Player.hideReflection)
    return gid
end

-- The host behind-layer combines flat reflections, the surf mount,
-- grass, tracks and ripples. The first three already have geometry.
-- Project the remaining live stamps on their real support, including
-- elevated sand. Keep all animation clocks and frame choices in game.
local function groundMarks(m,grid)
    local anims=Effects._anims
    if not anims then return end
    for i=1,#anims do
        local a=anims[i]
        local track=a.kind=="tracks" and a.visible
        if (track or a.kind=="ripple") and a.cx and a.cy and
                grid:at(a.cx,a.cy) then
            local sheet
            if track then sheet=Effects.loadSheet(a.sheet)
            else sheet=Effects.loadSheet("ripple",16,16,5) end
            local q=sheet and sheet.quads[a.frame or 0]
            if q then
                local u,v=slot(16,16)
                if u then
                    lg.setColor(1,1,1,1)
                    local sx0,sz0=a.hflip and -1 or 1,a.vflip and -1 or 1
                    lg.draw(sheet.image,q,u+(1-sx0)*8,v+(1-sz0)*8,0,sx0,sz0)
                    local x,z=a.cx,a.cy+(track and 0 or .375)
                    local y=(track and grid:surface(a.cx,a.cy) or 0)+.009
                    rectangle(m,x,x+1,y,y,z,z+1,u,v,16,16)
                end
            end
        end
    end
end
-- Older Game3 builds draw Surf inline in drawBehind. Use the same live
-- sheet and bob state without also drawing the flat reflections and grass.
local surfPosition=Effects.surfBlobWorldPos or function()
    local x,y=Player.px,Player.py
    if Player.surfHopping then
        x,y=(Player.targetX or Player.cellX)*16,(Player.targetY or Player.cellY)*16
    elseif Player.dismounting then
        x,y=Player.cellX*16,Player.cellY*16
    elseif not Player.surfing then return end
    return x-8,y-8+Effects.surfBlobY2()
end
local surfFrames={down=0,up=2,left=4,right=4}
local drawSurf=Effects.drawSurfBlob or function(u,v,facing,frame)
    local sheet=Effects.loadSheet("surf_blob",32,32,6)
    local quad=sheet and sheet.quads[(surfFrames[facing] or 0)+frame]
    if not quad then return end
    local flip=facing=="right"
    lg.setColor(1,1,1,1)
    lg.draw(sheet.image,quad,flip and u+32 or u,v,0,flip and -1 or 1,1)
    return true
end
local Field=not Effects.flyActive and require("src.core.game3.field")
local flyActive=Effects.flyActive or function()
    if Field._flyLanding then return true end
    for _,a in ipairs(Effects._anims) do
        if a.kind=="fly_out" or a.kind=="fly_in" then return true end
    end
end

local function groundEffects(m,g,cx,cy,grid,motion)
    if atlas==poses and not Player.surfing and not Player.surfHopping and not Player.dismounting
        and #Effects._anims==0 then return end
    local x,y=math.floor(cx)-192,math.floor(cy)-120
    local bx,by=surfPosition()
    local flying=flyActive()
    groundMarks(g,grid)
    if atlas==full and not flying then
        lg.setScissor(0,0,384,240)
        Effects.drawFront(x,y,Player.py)
        lg.setScissor()
        local l,t=x/16,y/16
        rectangle(g,l,l+24,.007,.007,t,t+15,0,0,384,240)
    end
    -- The mount and the fly sprite are part of the actor. A scripted
    -- hide must remove their reflections and shadows along with the rider.
    if bx and not FieldView.hideActors then
        local u,v=slot(32,32)
        local frame=Effects._surfBob and Surf.animCmdIndex(Effects._surfBob) or 0
        if u and drawSurf(u,v,Player.facing,frame) then
            local bob=Effects.surfBlobY2() or 0
            local dx,dy=0,0
            if motion then dx,dy=motion.x,motion.y end
            bx,by=bx+dx,by+dy
            local h=grid:surface((Player.px+dx)/16,(Player.py+dy)/16)
            billboard(m,(bx+16)/16,h-.19-bob*sy,(by+8-bob)/16+.75,u,v,32,32,actorKind(Player.hideReflection))
        end
    end
    if flying and not FieldView.hideActors then
        local u,v=slot(240,160)
        if u then
            lg.setScissor(u,v,240,160)
            Effects.drawFront(Player.px-112-u,Player.py-72-v,Player.py)
            lg.setScissor()
            billboard(m,Player.px/16+.5,.02-72*sy,Player.py/16+.82,u,v,240,160,8)
        end
    end
end

local function attachedEffects(m,g,ctx,grid)
    -- Collected every frame: mods add upright actors here (a renderer, no draw).
    for i=#effects,1,-1 do effects[i]=nil end
    Effects.collectActors(effects,ctx.cam.x,ctx.cam.y)
    for i=1,#effects do
        local a=effects[i]
        local blades=a.kind=="field_effect_grass" or a.kind=="field_effect_npc_grass"
        if a.renderer and not a.draw then
            custom(m,g,a)
        elseif a.kind=="field_effect_hot_springs" then
            local x,z=a.x/16,a.y/16
            local cell=grid:at(floor(x+.5),floor(z+.5))
            ripples(m,x+.5,z+.57,cell and cell.plate)
        elseif not blades and a.draw and a.kind~="field_effect_shadow" then
            local origin=(a.sortY or (a.y+.5))-.5
            local emote=a.kind=="field_effect_emote"
            local h=emote and 16 or max(1,min(16,origin+16-a.y))
            local u,v=slot(16,h)
            if u then
                lg.setScissor(u,v,16,h)
                a:draw(a.x-u,a.y-v)
                lg.setScissor()
                local support=grid:actorSurface(a.x/16,origin/16)
                billboard(m,a.x/16+.5,support+(emote and 1.65 or .02),origin/16+.83,u,v,16,h,8)
            end
        end
    end
end

-- FireRed's front plane only contains the warp arrow and airborne
-- particles. Grass and tracks are drawn on their own geometry.
local function frontActive()
    local arrow=require("src.core.game3.warp_arrow")._state
    if not arrow or arrow.visible or flyActive() then return true end
    local anims=Effects._anims
    for i=1,#anims do
        local k=anims[i].kind
        if k=="cut_grass_scatter" or k=="deoxys_rock_destroy" then return true end
    end
    return false
end

local function steps(list,ox,oy,bounds)
    for i=1,#list do
        local obj=list[i]
        if obj.moving and reach(obj,(obj.px or obj.cellX*16)+ox,(obj.py or obj.cellY*16)+oy,bounds) then return true end
    end
    return false
end
-- Whether anyone the last frame could show is in the middle of a step, here
-- or on a connected map. Without bounds, as in a room, everyone counts.
function A.walking(bounds)
    if FieldView.hideActors then return false end
    if steps(Objects.forDraw(),0,0,bounds) then return true end
    local engine=untamed()
    if engine then
        local actors=engine.actors
        for i=1,#actors do
            local a=actors[i]
            if a.moving and inView(a,bounds) then return true end
        end
    end
    local world=World.world
    if world then
        local current=World.current
        for i=1,#world do
            local entry=world[i]
            local list=entry.id~=current and Neighbors.forDraw(entry.id)
            if list and steps(list,entry.ox*16,entry.oy*16,bounds) then return true end
        end
    end
    return false
end

-- Only Mesh's vertex writer takes a row from here. Stationary events
-- append their own shared rows directly, so they never enter the pool.
local rows={__index=function(pool,i)
    local v={}
    pool[i]=v
    return v
end}
local bodyRows,markRows=setmetatable({},rows),setmetatable({},rows)
local nextBody,nextMarks=setmetatable({},rows),setmetatable({},rows)
local pools={bv={},bi={},mv={},mi={},nbv={},nbi={},nmv={},nmi={}}
local function clearArray(t)
    for i=#t,1,-1 do t[i]=nil end
    return t
end
local function rebasePatch(patch,dx,dz)
    local verts=patch.vertices
    for i=1,#verts do
        local p=verts[i]
        if not p.rebased then
            p[1],p[3]=p[1]+dx,p[3]+dz
            p.rebased=true
        end
    end
end
local function pack(ctx,grid,bounds,reset,motion,prior)
    prepare(frontActive(),reset,grid)
    local m,g=Mesh.new(atlas,0,0,1),Mesh.new(atlas,0,0,1)
    -- Idle.poses still reads the last frame. A connected view also
    -- marks its vertices as rebased, so keep those out of both pools.
    if not grid.dx then
        if prior and prior.body and prior.body.recycled==bodyRows then
            bodyRows,nextBody=nextBody,bodyRows
            markRows,nextMarks=nextMarks,markRows
            pools.bv,pools.nbv=pools.nbv,pools.bv
            pools.bi,pools.nbi=pools.nbi,pools.bi
            pools.mv,pools.nmv=pools.nmv,pools.mv
            pools.mi,pools.nmi=pools.nmi,pools.mi
        end
        m.vertices,m.indices=clearArray(pools.bv),clearArray(pools.bi)
        g.vertices,g.indices=clearArray(pools.mv),clearArray(pools.mi)
        m.recycled,g.recycled=bodyRows,markRows
    end
    g.grid=grid
    m.props=Props.batch(atlas,grid.dx,grid.dz,grid)
    -- Compensate for camera tilt so indoor poses retain square pixels.
    sy=sx/(Mesh.indoorRise or math.cos(math.rad(48.68)))
    local cx,cy=ctx.cam.x+ctx.vw/2,ctx.cam.y+ctx.vh/2
    groundEffects(m,g,cx,cy,grid,motion)
    local outline
    if not FieldView.hideActors then
        local first=#m.indices+1
        local playerGid=avatar(ctx,m,g,grid,motion)
        local playerIndex
        if #m.indices>=first then
            playerIndex=#m.vertices
            -- Preserve the surf mount in the same visibility mask. It is
            -- packed ahead of the rider and shares the actor mesh.
            if Player.surfing then first=1 end
            outline={first,#m.indices-first+1}
        end
        local buddy=Follower.actor()
        if buddy then custom(m,g,buddy) end
        local engine=untamed()
        local reskins=engine and engine.C and engine.C.OW_STATIC_RESKIN and engine.V and engine.V.reskin
        people(m,g,Objects.forDraw(),0,0,grid,bounds,motion,reskins)
        local world=World.world
        if world then
            local current=World.current
            for i=1,#world do
                local entry=world[i]
                if entry.id~=current then
                    local list=Neighbors.forDraw(entry.id)
                    if list then people(m,g,list,entry.ox*16,entry.oy*16,grid,bounds,motion,reskins) end
                end
            end
        end
        if engine then
            local actors=engine.actors
            for i=1,#actors do
                local a=actors[i]
                if inView(a,bounds,grid) then encounter(m,g,a,engine.flushOverlays) end
            end
            local fx=engine.Owe and engine.Owe.fx
            if fx then
                for i=1,#fx do
                    local a=fx[i]
                    if inView(a,bounds,grid) then encounter(m,g,a) end
                end
            end
        end
        if m.tags and playerIndex then anchor(m,playerIndex,nil,playerGid) end
        attachedEffects(m,g,ctx,grid)
    end
    if outline then outline[3]=#m.indices end
    return m,g,outline
end

function A.update(ctx,grid,bounds,reset,frame,prior,motion)
    local ok,m,g,outline=pcall(pack,ctx,grid,bounds,reset,motion,prior)
    local painted=painting
    if painting then lg.pop();painting=false end
    if not ok then error(m) end
    local props=Props.upload(m.props)
    if frame and not grid.dx and atlas==poses and not m.tags then
        frame.body,frame.marks,frame.outline,frame.painted=m,g,outline,painted
        -- The last upload is still bound. In particular, do not rotate
        -- either stream if the next idle sample has identical vertices.
        frame.matched=not reset and Idle.poses(frame,prior)
        if frame.matched then
            return #m.vertices>0 and oldActors or nil,#g.vertices>0 and oldGround or nil,outline,props
        end
    end
    if grid.dx then
        -- Native sprite packing and movement stay map-local. Rebase the
        -- complete mesh once, including rows shared across stationary frames.
        rebasePatch(m,grid.dx,grid.dz)
        rebasePatch(g,grid.dx,grid.dz)
    end
    -- Don't rewrite the previous frame's geometry while the GPU reads it.
    spareActors,oldActors=oldActors,spareActors
    spareGround,oldGround=oldGround,spareGround
    local actors=m:upload(oldActors,nil,true)
    oldActors=actors or oldActors
    local ground=g:upload(oldGround,nil,true)
    oldGround=ground or oldGround
    if (grid.outdoor or grid.cave) and not grid.dx and not FieldView.hideActors and Sprites.prefetch and Sprites._loaded then
        Props.prepare(grid,World.world,Sprites)
    end
    return actors,ground,outline,props,m.tags
end

function A.warmup()
    if posesReady then return end
    poses=poses or sheetCanvas(544)
    lg.push("all")
    lg.setCanvas(poses)
    lg.setScissor()
    lg.clear(0,0,0,0)
    Targets.erase(0,272,512,272)
    lg.pop()
    posesReady=true
end
function A.disposeField(release)
    release(oldActors,oldGround,spareActors,spareGround,poses,full)
end
return A
