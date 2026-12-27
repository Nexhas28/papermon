-- Build closed native Parts meshes in the coordinates of a clean cutout.
-- The front feet are at (lift, setback) = (0, 0). A top consumes depth,
-- a front consumes height. At the field angle row = rows - lift - setback.
local _,module=...
local Mesh=module("mesh")
local G={}
G.__index=G

function G.new(p,rows)
    return setmetatable({p=p,rows=rows},G)
end
function G:point(x,lift,setback)
    return self.p:pt(x,lift/Mesh.indoorRise,-setback/Mesh.indoorDepth)
end
function G.pixel(x,y)
    return {x+.5,y+.5,0,0}
end

-- Swatches are always sampled at the centre of one known foreground pixel.
-- A rectangular chart on a face follows the supplied winding.
function G:face(a,b,c,d,art,light)
    self.p:plane(a,b,c,d,art[1],art[2],art[3],art[4],light or 1)
end

function G:box(x,X,y,Y,near,far,body,front,top,side,back)
    assert(x<X and y<Y and near<far,"Empty cabinet part")
    local a,b=self:point(x,Y,far),self:point(X,Y,far)
    local c,d=self:point(X,Y,near),self:point(x,Y,near)
    local e,f=self:point(x,y,far),self:point(X,y,far)
    local g,h=self:point(X,y,near),self:point(x,y,near)
    self:face(a,b,c,d,top or body)
    self:face(d,c,g,h,front or body)
    self:face(a,d,h,e,side or body)
    self:face(c,b,f,g,side or body)
    self:face(b,a,e,f,back or body)
    self:face(h,g,f,e,body,.72)
end

-- Material on a convex polygon. The ring is clockwise when viewed from
-- outside. A common clamp keeps a chart continuous across triangle seams.
function G:triangle(a,b,c,art,light)
    local p=self.p
    local u,v=p.u+art[1]/16,p.v+art[2]/16
    if art[3]==0 and art[4]==0 then
        p.m:tri(a,b,c,u,v,u,v,u,v,light or 1)
    else
        local function uv(q)
            local x,z=(q[1]-p.x)*16,(q[3]-p.z)*16
            return p.u+x/16,p.v+(self.rows+z*Mesh.indoorDepth-(q[2]-p.height)*16*Mesh.indoorRise)/16
        end
        local s,t=uv(a)
        local S,T=uv(b)
        local r,w=uv(c)
        p.m:tri(a,b,c,s,t,S,T,r,w,light or 1,nil,nil,{u,v,u+art[3]/16,v+art[4]/16})
    end
end
function G:cap(ring,art,reverse)
    for i=2,#ring-1 do
        if reverse then self:triangle(ring[1],ring[i+1],ring[i],art,.86)
        else self:triangle(ring[1],ring[i],ring[i+1],art) end
    end
end

-- Use a centre fan when the perimeter has folds or extra vertices on
-- one edge. The centre lies in view of every edge of the polygon.
function G:fan(ring,centre,art,reverse)
    for i=1,#ring do
        local a,b=ring[i],ring[i%#ring+1]
        if reverse then self:triangle(centre,b,a,art,.86)
        else self:triangle(centre,a,b,art) end
    end
end

-- Connect two corresponding sections. Put a rim on the outside, then
-- connect to a smaller ring for an inset or a bevel.
function G:join(front,back,paint)
    assert(#front==#back)
    for i=1,#front do
        local j=i%#front+1
        local art=type(paint[1])=="number" and paint or paint[i]
        self:triangle(back[i],back[j],front[j],art)
        self:triangle(back[i],front[j],front[i],art)
    end
end

-- A closed front profile, in pairs of (x, lift). A different rear profile
-- allows the housing to taper away from the face.
function G:profile(outline,near,far,front,body,rear,tail)
    local a,b={},{}
    for i=1,#outline,2 do
        a[#a+1]=self:point(outline[i],outline[i+1],near)
        local r=tail or outline
        b[#b+1]=self:point(r[i],r[i+1],far)
    end
    self:cap(a,front)
    self:join(a,b,body)
    self:cap(b,rear,true)
end

-- An inset, gently convex CRT pane behind a one-pixel bevel. The back
-- closes at a constant setback so a separate hood can meet it exactly.
function G:screen(x,X,t,b,near,far,bezel,body,top)
    local function frame(i,d)
        local y,Y=self.rows-b+i-d,self.rows-t-i-d
        return {self:point(x+i,Y,d),self:point(X-i,Y,d),self:point(X-i,y,d),self:point(x+i,y,d)}
    end
    local rim,edge,centre=frame(0,near),frame(1,near+.42),frame(2.5,near+.1)
    local glass={x+1,t+1,X-x-2,b-t-2}
    self:join(edge,rim,bezel)
    self:join(centre,edge,glass)
    self:cap(centre,glass)
    local y,Y=self.rows-b-near,self.rows-t-near
    local rear={self:point(x,Y,far),self:point(X,Y,far),self:point(X,y,far),self:point(x,y,far)}
    self:join(rim,rear,top and {top,body,body,body} or body)
    self:cap(rear,body,true)
end

return G
