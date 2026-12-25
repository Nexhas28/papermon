-- Moveable scenery is owned by the event object list. A shape is valid
-- only for the matching native sheet and idle frame. Breaking, blinking,
-- recolouring and hiding are still driven by Gen1Recomp.
local _,module=...
local Mesh,P=module("mesh"),module("parts")
local Ships=module("vessels")
local Idle=module("idle")
local cache=setmetatable({},{__mode="k"})
local unit={getDimensions=function() return 1,1 end}
local sin,cos,pi=math.sin,math.cos,math.pi
local Prop={}
-- Fit a projection ellipse inside the opaque portion of the original
-- sprite. A transparent corner interpolated across a rounded surface
-- would cut a triangular hole, especially on the shadow pass.
local function safeRadius(p,u,v,rw,rh)
    local data=p.art
    if not data then return 1 end
    local h=rh*math.sqrt(.79^2+.39^2)
    local r=1
    for j=math.floor(v-h),math.floor(v+h) do
        for i=math.floor(u-rw),math.floor(u+rw) do
            if not p.opaque(i,j) then
                local dx=math.max(0,math.abs(i+.5-u)-.5)
                local dz=math.max(0,math.abs(j+.5-v)-.5)
                r=math.min(r,(dx/rw)^2+(dz/h)^2)
            end
        end
    end
    return .998*math.sqrt(r)
end
local function facet(p,a,b,c,light)
    p.m:tri(a[1],b[1],c[1],a[2]/16,a[3]/16,b[2]/16,b[3]/16,c[2]/16,c[3]/16,light,nil,22)
end
-- Each pole is a single point shared by the whole ring. Wind and
-- surface irregularities taper to zero there. Two small open rings
-- leave a pinhole and introduce spikes on a faceted silhouette.
local function spindle(p,x,y,z,rx,ry,rz,u,v,rw,rh,phase)
    local steps=10
    local count=6
    local fit=safeRadius(p,u,v,rw,rh)
    rw,rh=rw*fit,rh*fit
    local peak={p:pt(x,y+ry,z),u,v-rh*.79}
    local root={p:pt(x,y-ry,z),u,v+rh*.79}
    local previous
    for ring=1,count-1 do
        local theta=(.5-ring/count)*pi
        local r=cos(theta)
        local loop={}
        for i=0,steps-1 do
            local a=2*pi*i/steps
            local dx,dy,dz=r*sin(a),sin(theta),r*cos(a)
            local warp=phase and 1+.08*r*sin(phase+i*5+ring*1.6) or 1
            local q=v-rh*(dy*.79-dz*.39)
            loop[i]={p:pt(x+rx*dx*warp,y+ry*dy*warp,z+rz*dz*warp),u+rw*dx,q}
        end
        for i=0,steps-1 do
            local j=(i+1)%steps
            if previous then
                facet(p,previous[i],previous[j],loop[i],1.22)
                facet(p,loop[i],previous[j],loop[j],1.22)
            else facet(p,loop[i],peak,loop[j],1.22) end
            if ring==count-1 then facet(p,loop[i],loop[j],root,1.22) end
        end
        previous=loop
    end
end
local Canopy=module("canopy")
local function tree(p)
    if not p.art then return false end
    -- The trunk and fork meet inside the crown. Keep the same tapered
    -- limbs as the larger trees, in the event mesh's cell coordinates.
    p:lathe(8,8,2.18,1.22,0,9,0x80622a,0x66542e,8,{6.16,10.05,3.68,3.9,1.19})
    Canopy.branch(p.m,0,.35,0,-.24,.71,.07,.08,.05,6,0x755426)
    Canopy.branch(p.m,0,.38,0,.24,.8,-.04,.09,.05,6,0x755426)

    -- Shape the two lobes along the outdoor sight line. Moving a corner
    -- along this axis adds volume without shifting its projected texel.
    local tilt=Mesh.outdoorDepth
    local rise=math.sqrt(1-tilt*tilt)
    -- Include the fork between the leaves so its bark meets the trunk
    -- without exposing the background through the branch junctions.
    -- This prototype is first needed on map entry. Read each texel once
    -- and share the two projected points where adjacent faces meet.
    -- A spare column keeps the left and right neighbours transparent.
    local crown,front,back={},{},{}
    for v=0,10 do
        for x=0,15 do crown[v*17+x]=p.opaque(x,v) end
    end
    local function corner(i,x,v)
        if front[i] then return front[i],back[i] end
        local left=1-((x-3.8)/4.3)^2-((v-6.4)/4.7)^2
        local right=1-((x-12)/4.5)^2-((v-4.1)/4.4)^2
        local fork=1-((x-8)/3)^2-((v-9)/3)^2
        local depth=4.2*math.sqrt(math.max(.02,left,right,.32*fork))
        local y,z=12+(5-v)*rise,8+(v-5)*tilt
        front[i],back[i]=p:pt(x,y+depth*tilt,z+depth*rise),p:pt(x,y-depth*tilt,z-depth*rise)
        return front[i],back[i]
    end
    for v=0,10 do
        if p.checkpoint and v%2==0 then p.checkpoint() end
        for x=0,15 do
            local i=v*17+x
            if crown[i] then
                local a,A=corner(i,x,v)
                local b,B=corner(i+1,x+1,v)
                local c,C=corner(i+18,x+1,v+1)
                local d,D=corner(i+17,x,v+1)
                local u,t=x+.5,v+.5
                p:plane(a,b,c,d,u,t,0,0,1.08,22)
                p:plane(B,A,D,C,u,t,0,0,1.08,22)
                -- Only the outline needs walls. Adjacent pixels share corners.
                if not crown[i-17] then p:plane(A,B,b,a,u,t,0,0,1.08,22) end
                if not crown[i+1] then p:plane(B,C,c,b,u,t,0,0,1.08,22) end
                if not crown[i+17] then p:plane(C,D,d,c,u,t,0,0,1.08,22) end
                if not crown[i-1] then p:plane(D,A,a,d,u,t,0,0,1.08,22) end
            end
        end
    end

    -- Follow the original ground tuft. A flat octagonal cap made a
    -- second false shadow on grass and an unrelated green spot on sand.
    p:lathe(8,8,2.38,1.71,.12,1.79,0x80622a,0x655422)
    for j=12,15 do
        if p.checkpoint then p.checkpoint() end
        for i=3,12 do
            if p.opaque(i,j) then
                local r,g=p.swatch(i,j)
                local h=g>r and (.52+.44*g) or .69
                local y=4.82+(j-12)*1.58
                p:box(i,0,y,i+1,h,y+1.58,g>r and 0x365a20 or 0x735628)
                p:top(i,i+1,y,y+1.58,h+.03,i+.14,j+.14,.72,.72,1.17)
            end
        end
    end
end
-- Orient the front hemisphere along the field sight line. The button
-- keeps its original pixel pitch while the band continues around the back.
local function ball(p)
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local previous
    local function point(x,y,z)
        local pos=p:pt(8+5*x,5+5*(rise*y+depth*z),8+5*(rise*z-depth*y))
        return {pos,8+5*x,10-5*y,y+.23*z}
    end
    -- Adjacent columns carry the outline and body colours. Both have a
    -- single black texel between red and white, one row higher at the edge.
    local function row(vertex,center)
        return (center+math.max(-1,math.min(1,-4*vertex[4])))/16
    end
    local function paint(a,b,c,edge)
        local u=(edge and 3.5 or 4.5)/16
        local v=edge and 9.5 or 10.5
        p.m:tri(a[1],b[1],c[1],u,row(a,v),u,row(b,v),u,row(c,v),1.1,nil,22)
    end
    for j=0,20 do
        if p.checkpoint and j%4==0 then p.checkpoint() end
        local angle=j*pi/10
        local dx,dy=-sin(angle),cos(angle)
        local loop={}
        for k=0,12 do
            local r=sin(k*pi/12)
            loop[k]=point(r*dx,r*dy,cos(k*pi/12))
            if previous and k>0 then
                local a,b,c,d=previous[k-1],loop[k-1],loop[k],previous[k]
                if k<=3 then
                    if k>1 then facet(p,a,b,c,1.15) end
                    facet(p,a,c,d,1.15)
                else
                    -- Sample the shell, edge and seam inside the opaque art.
                    -- The silhouette never crosses the transparent corners.
                    local edge=k==5 or k==6
                    paint(a,b,c,edge)
                    if k<12 then paint(a,c,d,edge) end
                end
            end
        end
        previous=loop
    end
end
-- Wrap the actual opaque 16x16 sprite silhouette into a closed rounded stone
-- along the field sight line. Each front pixel keeps its native centre UV and
-- dark outline while outer corners soften and the back stays warm rock tones.
local function mineral(p,maxDepth,backScale,style)
    if not p.art then return false end
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local function key(x,y) return y*17+x+1 end
    local mask,pool,feat={},{},{}
    local minY,maxY=16,-1
    local checkFeat=style=="fossil" or style=="broken"
    for v=0,15 do
        if p.checkpoint and v%2==0 then p.checkpoint() end
        for u=0,15 do
            if p.opaque(u,v) then
                local k=key(u,v)
                mask[k]=true
                if v<minY then minY=v end
                if v>maxY then maxY=v end
                local r,g,b=p.swatch(u,v)
                local lum=.3*r+.59*g+.11*b
                local warm=(r+g)*.5-b
                pool[#pool+1]={u+.5,v+.5,lum,warm}
                if checkFeat then
                    if style=="fossil" and b>r-.04 and b>.35 then feat[k]=true
                    elseif style=="broken" and lum<.08 then feat[k]=true end
                end
            end
        end
    end
    if maxY<minY then return false end
    local warm={}
    for _,s in ipairs(pool) do
        if s[3]>.05 and s[4]>-.02 then warm[#warm+1]=s end
    end
    local swatches=#warm>0 and warm or pool
    table.sort(swatches,function(a,b) return a[3]<b[3] end)
    local dark=swatches[1]
    local mid=swatches[math.floor(#swatches/2)+1]
    local cy=(minY+maxY+1)*.5

    local exterior={}
    for y=-1,16 do
        for x=-1,16 do
            if x<0 or y<0 or x>15 or y>15 or not mask[key(x,y)] then
                if (x>0 and mask[key(x-1,y)]) or (x<15 and mask[key(x+1,y)])
                    or (y>0 and mask[key(x,y-1)]) or (y<15 and mask[key(x,y+1)]) then
                    exterior[#exterior+1]={x,y}
                end
            end
        end
    end
    local dist,smooth={},{}
    for y=0,16 do
        if p.checkpoint and y%2==0 then p.checkpoint() end
        for x=0,16 do
            local k=key(x,y)
            if (x==0 or y==0 or not mask[key(x-1,y-1)])
                or (x==16 or y==0 or not mask[key(x,y-1)])
                or (x==0 or y==16 or not mask[key(x-1,y)])
                or (x==16 or y==16 or not mask[key(x,y)]) then
                dist[k],smooth[k]=0,0
            else
                local best2=math.huge
                for _,e in ipairs(exterior) do
                    local dx=math.max(e[1]-x,0,x-e[1]-1)
                    local dy=math.max(e[2]-y,0,y-e[2]-1)
                    local d2=dx*dx+dy*dy
                    if d2<best2 then best2=d2 end
                end
                local best=math.sqrt(best2)
                dist[k],smooth[k]=best,best
            end
        end
    end
    for _=1,2 do
        local nxt={}
        for k,v in pairs(smooth) do nxt[k]=v end
        for y=1,15 do
            for x=1,15 do
                local k=key(x,y)
                if dist[k]>0 then
                    nxt[k]=(smooth[k]*4+smooth[key(x-1,y)]+smooth[key(x+1,y)]
                        +smooth[key(x,y-1)]+smooth[key(x,y+1)])*.125
                end
            end
        end
        smooth=nxt
    end
    local maxS=0
    for _,v in pairs(smooth) do if v>maxS then maxS=v end end
    if maxS<=0 then maxS=1 end

    -- Relax degree-2 boundary corners so 3/4 views stay rounded without
    -- clipping the outer outline pixels.
    local px,py={},{}
    local adj={}
    local function link(a,b)
        local list=adj[a]
        if not list then list={}; adj[a]=list end
        list[#list+1]=b
    end
    for y=0,16 do
        for x=0,16 do
            local k=key(x,y)
            px[k],py[k]=x,y
        end
    end
    for v=0,15 do
        if p.checkpoint and v%2==0 then p.checkpoint() end
        for u=0,15 do
            if mask[key(u,v)] then
                if v==0 or not mask[key(u,v-1)] then link(key(u,v),key(u+1,v)) link(key(u+1,v),key(u,v)) end
                if u==15 or not mask[key(u+1,v)] then link(key(u+1,v),key(u+1,v+1)) link(key(u+1,v+1),key(u+1,v)) end
                if v==15 or not mask[key(u,v+1)] then link(key(u+1,v+1),key(u,v+1)) link(key(u,v+1),key(u+1,v+1)) end
                if u==0 or not mask[key(u-1,v)] then link(key(u,v+1),key(u,v)) link(key(u,v),key(u,v+1)) end
            end
        end
    end
    for _=1,2 do
        local nx,ny={},{}
        for k,v in pairs(px) do nx[k],ny[k]=v,py[k] end
        for k,nbs in pairs(adj) do
            if #nbs==2 then
                local a,b=nbs[1],nbs[2]
                nx[k]=px[k]+((px[a]+px[b])*.5-px[k])*.42
                ny[k]=py[k]+((py[a]+py[b])*.5-py[k])*.42
            end
        end
        px,py=nx,ny
    end

    local function heightAt(x,y,side)
        local t=smooth[key(x,y)]/maxS
        if t<=0 then return 0 end
        local base=maxDepth*math.sqrt(math.max(0,1-(1-t)*(1-t)))
        if side<0 then return base*backScale end
        local fade=math.min(1,t*3)
        if checkFeat then
            local hits,feature=0,0
            for oy=-1,0 do
                for ox=-1,0 do
                    local u,v=x+ox,y+oy
                    if u>=0 and v>=0 and u<16 and v<16 then
                        local k=key(u,v)
                        if mask[k] then
                            hits=hits+1
                            if feat[k] then feature=feature+1 end
                        end
                    end
                end
            end
            if hits>0 and feature>0 then
                base=base+(style=="fossil" and .35 or -.42)*fade*(feature/hits)
            end
        end
        return base
    end

    local low=math.huge
    local vcache={{},{}}
    local function vertex(x,y,side)
        local k=key(x,y)
        local bank=vcache[side>0 and 1 or 2]
        local entry=bank[k]
        if entry then return entry[1],entry[2] end
        local h=heightAt(x,y,side)
        local d=side>0 and h or -h
        local pos=p:pt(px[k],(cy-py[k])*rise+d*depth,8+(py[k]-cy)*depth+d*rise)
        if pos[2]<low then low=pos[2] end
        bank[k]={pos,h}
        return pos,h
    end
    local function tri(a,b,c,u,v,light)
        local s,t=(u+.5)/16,(v+.5)/16
        p.m:tri(a,b,c,s,t,s,t,s,t,light,nil,22)
    end
    local function emitQuad(a,ha,b,hb,c,hc,d,hd,u,v,light)
        -- Avoid putting a diagonal on d=0 when opposite corners lie on the
        -- rim, which would make front and back share a zero-thickness edge.
        local ac=(ha==0 and hc==0) and math.huge or math.abs(ha-hc)
        local bd=(hb==0 and hd==0) and math.huge or math.abs(hb-hd)
        if ac<=bd then
            tri(a,b,c,u,v,light)
            tri(a,c,d,u,v,light)
        else
            tri(a,b,d,u,v,light)
            tri(b,c,d,u,v,light)
        end
    end
    for v=0,15 do
        if p.checkpoint and v%2==0 then p.checkpoint() end
        for u=0,15 do
            if mask[key(u,v)] then
                local a,ha=vertex(u,v,1)
                local b,hb=vertex(u+1,v,1)
                local c,hc=vertex(u+1,v+1,1)
                local d,hd=vertex(u,v+1,1)
                local A,hA=vertex(u,v,-1)
                local B,hB=vertex(u+1,v,-1)
                local C,hC=vertex(u+1,v+1,-1)
                local D,hD=vertex(u,v+1,-1)
                emitQuad(a,ha,b,hb,c,hc,d,hd,u,v,1.09)
                local inner=(smooth[key(u,v)]+smooth[key(u+1,v)]
                    +smooth[key(u,v+1)]+smooth[key(u+1,v+1)])*.25/maxS
                local sw=((cy-(v+.5))*.04+inner*.45>.24) and mid or dark
                emitQuad(B,hB,A,hA,D,hD,C,hC,sw[1]-.5,sw[2]-.5,1.02)
            end
        end
    end
    for _,v in ipairs(p.m.vertices) do v[2]=v[2]-low end
end
local function stone(p) return mineral(p,7.4,.96,"boulder") end
local function fossil(p)
    -- Low relief in an oval stone matrix, rather than a free-floating shell.
    return mineral(p,4.9,.85,"fossil")
end
local function broken(p) return mineral(p,5.8,.92,"broken") end
-- Small tabletop items take their face art from the live sprite.
local function journal(p)
    p:case(2.29,0,1.79,13.71,1.15,14.21,.55,0x513673,0xae5544)
    p:top(2.47,13.53,1.98,14.02,1.19,3.25,2.02,12.37,12.85,1.08)
    p:front(2.9,13.1,.08,1.12,14.25,4.1,14.04,10.8,.87,1.19)
end
local function pokedex(p)
    if not p.art then return false end
    -- Keep the whole native cover, including the outline and any side tab.
    -- Only the silhouette comes from the sheet. Colour stays on the live atlas.
    local left,top,right,bottom=16,16,0,0
    local columns={}
    for u=0,15 do
        local first,last
        for v=0,15 do
            if p.opaque(u,v) then first,last=first or v,v+1 end
        end
        if first then
            columns[u]={first=first,last=last}
            left,top=math.min(left,u),math.min(top,first)
            right,bottom=u+1,math.max(bottom,last)
        end
    end
    if bottom<=top then return false end

    -- Fold whole rows down the front of the case. Each column keeps the
    -- same texel pitch across the lid, even where the corners step in.
    local width,depth,height=13.5,10.6,4.2
    local rim=math.floor((bottom-top)*height/(depth+height)+.5)
    local dx,dz=width/(right-left),depth/(bottom-top-rim)
    local function x(u) return 1.55+(u-left)*dx end
    local function z(v) return 2.7+(v-top)*dz end
    for _,c in pairs(columns) do
        -- Even a tab shorter than the rim needs one texel on the lid.
        c.back=math.min(c.first,bottom-rim-1)
        c.front=math.max(c.back+1,c.last-rim)
    end
    for u=left,right-1 do
        local c=columns[u]
        if c then
            local l,r=x(u),x(u+1)
            local back,front=z(c.back),z(c.front)
            local rows=c.front-c.back
            local fold=c.first+rows
            p:top(l,r,back,front,height,u,c.first,1,rows,1,22)
            p:front(l,r,0,height,front,u,math.min(fold,c.last-.5),1,c.last-fold,1.14,22)
            p:front(r,l,0,height,back,u+.5,c.first+.5,0,0,1,22)
            p:top(l,r,front,back,0,u+.5,c.last-.5,0,0,.85,22)

            -- Close only exposed steps, using the adjacent outline pixel.
            local function side(neighbour,s,t,f,v)
                if neighbour and v>=neighbour.back and v<neighbour.front then return end
                p:plane(p:pt(s,height,t),p:pt(s,height,f),p:pt(s,0,f),p:pt(s,0,t),
                    u+.5,c.first+v-c.back+.5,0,0,1,22)
            end
            for v=c.back,c.front-1 do
                side(columns[u-1],l,z(v),z(v+1),v)
                side(columns[u+1],r,z(v+1),z(v),v)
            end
        end
    end
end
local function note(p)
    p:case(2.62,0,1.61,13.38,.83,14.39,.51,0x704734,0xe3c184)
    p:top(2.83,13.17,1.78,14.19,.88,2.08,1.07,11.84,13.86,1.05)
    p:box(5.41,.84,1.53,10.59,1.51,3.86,0x58576c)
    p:top(5.59,10.41,1.66,3.62,1.55,5.1,1.14,5.8,1.83,1.28)
end

-- Crown, girdle and pavilion are facets of one cut. Both stones
-- use the live sprite to supply colour, highlights and dark bevels.
local outline={{3.7,7.45},{7.59,3.37},{11.37,3.29},{11.46,6.52},{7.54,10.48},{4.24,10.41}}
local function gem(p)
    local function point(j,scale,h,sample)
        local q=outline[j]
        local x,z=q[1]-7.75,q[2]-6.92
        return {p:pt(8+scale*x,h,8+scale*z),7.75+sample*x,6.92+sample*z}
    end
    -- Sample inside each native colour band on the sloping facets.
    -- Stretching the thin outer outline across a bevel produces stripes.
    local function plane(a,b,c,u,v,light)
        p.m:tri(a[1],b[1],c[1],u/16,v/16,u/16,v/16,u/16,v/16,light,nil,22)
    end
    local top={p:pt(8,7.25,8),7.9,5.37}
    local bottom={p:pt(8,0,8),8,10.32}
    for i=1,#outline do
        local j=i%#outline+1
        local a,b=point(i,.88,6.94,.81),point(j,.88,6.94,.81)
        local c,d=point(i,1.41,3.18,.99),point(j,1.41,3.18,.99)
        local e,f=point(i,.56,0,.62),point(j,.56,0,.62)
        facet(p,top,a,b,1.18)
        local u,v=7.5,6.5
        if i==1 then u,v=9.5,3.5
        elseif i==3 or i==4 then u,v=4.5,9.5
        elseif i==6 then u,v=6.5,4.5 end
        plane(b,a,c,u,v,1.18)
        plane(b,c,d,u,v,1.02)
        plane(d,c,e,4.5,9.5,.9)
        plane(d,e,f,4.5,9.5,.76)
        plane(bottom,f,e,5.5,9.5,.78)
    end
end
local function amber(p)
    spindle(p,8,4.37,8,5.32,4.37,5.06,8.34,10.47,4.31,3.61,.52)
end
local function prism(p)
    local top={p:pt(16,18.3,7.7),16,17.1}
    local corners={{8.15,11.48},{23.85,11.48},{16,1.14}}
    for j=1,3 do
        local a,b=corners[j],corners[j%3+1]
        local l={p:pt(a[1],1.63,a[2]),9.6,29.88}
        local r={p:pt(b[1],1.63,b[2]),22.4,29.88}
        local u={p:pt(a[1],0,a[2]),9.6,31.7}
        local v={p:pt(b[1],0,b[2]),22.4,31.7}
        facet(p,top,r,l,1.19)
        facet(p,l,v,u,1.09)
        facet(p,l,r,v,1.09)
        facet(p,{p:pt(16,0,8),16,31.1},u,v)
    end
end

-- One pitched sprite keeps the ears and full outline at native scale.
-- Keep both ends inside the footprint so the head clears the furniture.
local function plush(p)
    if not p.art then return false end
    local h=(22-15*Mesh.indoorDepth)/Mesh.indoorRise
    p:plane(p:pt(4,h,0),p:pt(28,h,0),p:pt(28,0,15),p:pt(4,0,15),4,9,24,22,1.1,16)
end
local function sign(p,height,red)
    local metal=height==32 or red
    local color=metal and 0x757887 or 0x816633
    local y=metal and 16 or 14
    if metal then
        for _,x in ipairs({1.8,12.36}) do p:box(x,0,7,x+1.91,6,9,color) end
    else p:box(6.44,0,7,9.56,6,9,color) end
    p:case(.3,4,6.42,15.7,y,9.36,.63,color,metal and 0xb9c0d0 or 0xebcb79)
    p:front(.41,15.59,4.29,y-.31,9.42,.51,height-14.9,14.95,10.71,1.11)
    if height==32 then
        p:box(.57,13,6.51,15.4,18,9.35,color)
        p:front(.77,15.23,13.05,17.92,9.43,1,16.3,14,4.1)
        p:box(2.98,17.7,6.78,13.02,19.65,9.42,0xbcc5d0)
        p:front(3,13,17.87,19.76,9.47,3,14,10,2.3)
    end
end
local shapes={
    [92]={16,16,ball,.71,staged=true},[93]={16,16,journal,.85},[94]={16,16,pokedex,.83,staged=true},
    [95]={16,16,tree,1.23,staged=true},
    [96]={16,16,broken,1.04,staged=true},[97]={16,16,stone,1.11,staged=true},[98]={16,16,fossil,.95,staged=true},
    [99]={16,16,gem,.77},[100]={16,16,gem,.77},[101]={16,16,amber,.8},
    [102]={16,32,function(p) sign(p,32,true) end,.9},
    [103]={16,16,function(p) sign(p,16,true) end,.9},
    [104]={16,16,function(p) sign(p,16,false) end,.85},
    [105]={16,16,note,.78},[106]={32,32,prism,1.04},[107]={32,32,plush,1.34},
    [108]={64,64,Ships.ferry,nil,17,staged=true},
    [151]={128,64,Ships.liner,nil,18,staged=true},
}
local function prototype(sheet,spec,checkpoint)
    if cache[sheet] then return cache[sheet] end
    -- Store unnormalised source pixels. The animation atlas repacks every
    -- frame, so placement happens at submission without a GPU readback.
    local shape=Mesh.new(unit)
    shape.kind=16
    local p=P.at(shape,nil,-spec[1]/32,-(spec[5] or 8)/16,0,0)
    p.checkpoint=checkpoint
    local art=sheet.imageData
    if art and sheet.quads and sheet.quads[0] then
        local x,z,w,h=sheet.quads[0]:getViewport()
        p.art=art
        function p.swatch(i,j) return art:getPixel(i+x,j+z) end
        function p.opaque(i,j)
            if i<0 or j<0 or i>=w or j>=h then return false end
            return select(4,art:getPixel(i+x,j+z))>=.5
        end
    end
    if spec[3](p)==false then return end
    for _,v in ipairs(shape.vertices) do if v[9]==21 then v[9]=22 end end
    shape.bounds=Mesh.bounds(shape)
    shape.live=not Idle.fixed(shape.vertices)
    cache[sheet]=shape
    return shape
end
-- The neighbouring layout can be in the patch before the host makes
-- its actors visible. Prepare at most one expensive prototype per patch.
-- The live actor still owns the pose, palette, atlas slot and GPU upload.
local function candidate(g,world,loaded,done)
    for _,entry in ipairs(world or {}) do
        for _,obj in ipairs(entry.def and entry.def.objects or {}) do
            local id=tonumber(obj.graphicsId or obj.graphics)
            local spec=shapes[id]
            if spec and spec.staged and not (done and done[id]) and not cache[loaded[id]] and tonumber(obj.x) and tonumber(obj.y)
                and g:at(obj.x+(entry.ox or 0),obj.y+(entry.oy or 0)) then
                return {id=id,tries=0}
            end
        end
    end
    return false
end
function Prop.prepare(g,world,sprites)
    if g.propWork==nil then g.propWork=candidate(g,world,sprites._loaded,g.propDone) end
    local job=g.propWork
    if not job then return end
    local function finish()
        g.propDone=g.propDone or {}
        g.propDone[job.id]=true
        g.propWork=nil
    end
    local sheet=sprites._loaded[job.id]
    if not sheet and not job.thread and job.tries<12 then
        -- Allow several host visibility scans to evict a distant request.
        -- Keep the host's priority if queued. Never force a decode.
        sprites.prefetch(job.id)
        job.tries=job.tries+1
        return
    end
    local spec=shapes[job.id]
    if not sheet or cache[sheet] or job.sheet and job.sheet~=sheet
        or sheet.width~=spec[1] or sheet.height~=spec[2] then
        finish()
        return
    end
    if not job.thread then
        job.sheet=sheet
        job.thread=coroutine.create(prototype)
    end
    -- If a live draw gets here first its complete shape wins. A failed
    -- speculative build leaves that ordinary synchronous path untouched.
    local ok=coroutine.resume(job.thread,sheet,spec,coroutine.yield)
    if not ok or coroutine.status(job.thread)=="dead" then finish() end
end
-- Field objects move, disappear and change their sprite atlas slots.
-- Their geometry does not. Keep one GPU mesh for each native sheet
-- and submit only the placement and live material offset on each draw.
-- The same list drives shadows, reflections, the field and the sight line.
local scale={1,1,1}
function Prop.batch(texture,dx,dz,grid)
    return {grid=grid,texture=texture,dx=dx or 0,dz=dz or 0,unit=1,manual=true,draws={}}
end
function Prop.place(batch,id,sheet,x,y,z,u,v,opts)
    local spec=shapes[id]
    if not spec or (opts.frame or 0)~=0 or (opts.alpha or 1)<.999
        or sheet.width~=spec[1] or sheet.height~=spec[2] then return false end
    local shape=prototype(sheet,spec)
    if not shape then return false end
    local px,pz=x+batch.dx,z+batch.dz
    -- Grid spacing moves the anchor, while a free-standing event
    -- keeps its local depth and the circular profile of its prototype.
    local pitch=Mesh.indoorDepth/Mesh.viewDepth(batch.grid)
    local dims=pitch==1 and scale or {1,1,pitch}
    local args={{px,y,pz,1},dims,{u,v}}
    -- Keep event order for two silhouettes that share an edge.
    local list=batch.draws
    local run=list[#list]
    if run and not run.shared and run[1]==shape and run.hideReflection==opts.hideReflection then
        run[2]=run[2]+1
        run[3][run[2]]=args
    else
        list[#list+1]={shape,1,{args},hideReflection=opts.hideReflection}
    end
    return true,spec[4]
end
function Prop.upload(batch)
    if #batch.draws==0 then return end
    for _,row in ipairs(batch.draws) do
        local shape=row[1]
        if not shape.gpu then
            shape.texture=batch.texture
            shape.gpu=shape:upload()
            shape.vertices,shape.indices=nil,nil
        elseif shape.texture~=batch.texture then
            shape.gpu:setTexture(batch.texture)
            shape.texture=batch.texture
        end
        row[1],row.live=shape.gpu,shape.live
    end
    return batch
end
function Prop.disposeField(release)
    for _,shape in pairs(cache) do release(shape.gpu) end
end
return Prop
