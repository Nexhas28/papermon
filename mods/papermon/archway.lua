-- The entrance follows the face slope above its fixed threshold.
-- The face sits at the same front plane as the stone opening. The
-- recessed dark throat and lip never become part of the top texture.
return function(m,g,x,z,wall,pair,scale,slope,toe,level)
    local f=z+(toe or 1)+.064
    scale,level=scale or 1,level or 0
    local function point(X,Y,depth)
        return {x+X,level+Y,f-depth-Y*(slope or 0)}
    end
    local centers={{.17,0},{.17,.54},{.255,.71},{.39,.803},
        {.61,.803},{.745,.71},{.83,.54},{.83,0}}
    local u,v=g:sampleOr(wall,x,z,pair)
    local a,b
    for _,q in ipairs(centers) do
        local X,Y=q[1],q[2]*scale
        local delta=(X-.5)*.35
        local rise=Y>.32 and .086 or 0
        local c=point(X,Y,0)
        local d=point(X+delta,Y+rise,.036)
        if a then
            m:quad(b,d,c,a,u+.12,v+.247,.39,.39,1.20)
            m:solid(a,c,{c[1],c[2],c[3]-.075},{a[1],a[2],a[3]-.075},0x392937)
            m:triangle({x+.5,level,f-.025},{a[1],a[2],a[3]-.025},{c[1],c[2],c[3]-.025},0x171526)
        end
        a,b=c,d
    end
    m:box({x+.12,level+.002,f-.03},{x+.88,level+.07,f+.22},0x767080)
end
