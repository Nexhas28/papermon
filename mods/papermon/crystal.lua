-- Fold rectangular regions of the host's live Crystal map. The original
-- rows above the fold cover the top, the remaining rows face south.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local C={}

-- Furniture standing on "foot", "lift" rows tall. The rows from "first" up
-- to its face are the top, moved forward by the height they gained.
local function stand(p,x,X,first,foot,lift,side)
    local height=lift/Mesh.indoorRise
    local back,split=first+lift,foot-lift
    p:top(x,X,back,foot,height,x,first,X-x,split-first,1)
    p:front(x,X,0,height,foot,x,split,X-x,lift,1)
    local u,w=x,1
    if side then u,w=side,X-side end
    for z=back,foot-1,side and w or foot-back do
        local Z=math.min(foot,side and z+w or foot)
        local part=side and Z-z or 1
        p:plane(p:pt(x,height,z),p:pt(x,height,Z),p:pt(x,0,Z),p:pt(x,0,z),u,split,part,lift,.92)
        p:plane(p:pt(X,height,Z),p:pt(X,height,z),p:pt(X,0,z),p:pt(X,0,Z),side and u or X-1,split,part,lift,.92)
    end
    p:plane(p:pt(X,height,back),p:pt(x,height,back),p:pt(x,0,back),p:pt(X,0,back),x,split,1,lift,.8)
end

function C.building(p,size)
    local w,h=size.width,size.height
    module("crystal_facades").draw(p,{key=h>32 and "johto_house" or "johto_cottage",art={0,0,w,h},w=w/16,h=h/16})
end

-- The cupboard hangs on the wall. The planks under it and beside the
-- fridge belong to the wall itself.
function C.kitchen(p)
    local rise=Mesh.indoorRise
    p:front(0,32,8/rise,16/rise,16.05,0,0,32,8,1)
    stand(p,0,32,16,32,8)
    stand(p,32,48,8,32,18)
end
function C.television(p)
    stand(p,0,16,8,32,18)
    stand(p,16,32,16,32,8)
end
-- The planks on the end of the partition run along both of its sides.
function C.divider(p) stand(p,0,16,0,64,16,0) end
function C.table(p)
    -- The apron and the feet are painted over the walkable cell below.
    local rise=Mesh.indoorRise
    local top,rim=6/rise,4/rise
    p:top(0,32,6,38,top,0,0,32,32,1)
    p:front(1,31,rim,top,38,1,32,30,2,1)
    for _,x in ipairs({1,26}) do
        p:front(x,x+5,1/rise,rim,38,x,34,5,3,1)
        p:front(x+1,x+4,0,1/rise,38,x+1,37,3,1,1)
    end
    for _,x in ipairs({1,31}) do
        local z,Z=x==1 and 6 or 38,x==1 and 38 or 6
        p:plane(p:pt(x,top,z),p:pt(x,top,Z),p:pt(x,rim,Z),p:pt(x,rim,z),x==1 and 1 or 30,32,1,2,.9)
    end
end

function C.downstairs(image)
    local rear,front=Mesh.new(image),Mesh.new(image)
    local p=Parts.at(rear,nil,0,0)
    -- Keep the exit mat at its host position. The stairs and the four
    -- stools stand on clean boards, without the shadow painted beside them.
    -- Continue the clean boards under raised furniture and fixtures.
    for z=0,7 do
        for x=0,9 do
            local divider=x==3 and z<4
            local tableTop=x>=5 and x<=6 and z>=3 and z<=5
            local fixture=z==0 or z==1 and x<6
            local stool=(x==4 or x==7) and (z==3 or z==4)
            local u=(divider or tableTop or fixture or stool) and 8 or x
            local v=fixture and 2 or z
            p:top(x*16,x*16+16,z*16,z*16+16,0,u*16,v*16,16,16,1)
        end
    end
    -- Whoever sits on a stool is drawn over it.
    local first=#rear.vertices+1
    for _,x in ipairs({4,7}) do
        for z=3,4 do
            module("catalogue_home").stool(Parts.at(rear,nil,x+.125,z+.875,x+.125,z+.125))
        end
    end
    -- Keep the seat's texels inside the swatches its cutout was given.
    for i=first,#rear.vertices do
        local v=rear.vertices[i]
        for k=4,5 do v[k]=math.max(v[k+9],math.min(v[k+11],v[k])) end
    end
    -- One wall runs behind everything. Where furniture hides its lower half
    -- the planks above carry on down, and the partition borrows its neighbour.
    local rise=Mesh.indoorRise
    for x=0,8 do
        local u=x==3 and 6 or x
        local whole=x<2 or u>4
        p:front(x*16,x*16+16,8/rise,16/rise,16,u*16,x<2 and 8 or 0,16,8,1)
        p:front(x*16,x*16+16,0,8/rise,16,u*16,whole and 8 or 0,16,8,1)
    end
    module("catalogue_home").stairs(Parts.at(rear,nil,9,1,9,0))
    C.kitchen(p)
    C.television(Parts.at(rear,nil,4,0))
    C.divider(Parts.at(front,nil,3,0))
    local divider=#front.indices
    C.table(Parts.at(front,nil,5,3))
    return rear,front,{{64,divider},{80,#front.indices}}
end

return C
